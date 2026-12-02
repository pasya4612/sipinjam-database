-- PostgreSQL translation of the report's mixed stored-program examples.
-- A persisted member row lock serializes borrowing, fine creation and payment.
CREATE OR REPLACE FUNCTION hitung_hari_terlambat(p_id_pinjam integer)
RETURNS integer LANGUAGE sql STABLE AS $$
  SELECT greatest(coalesce(tanggal_kembali_aktual, CURRENT_DATE) - tanggal_batas_kembali, 0)
    FROM peminjaman WHERE id_pinjam = p_id_pinjam;
$$;

CREATE OR REPLACE FUNCTION validasi_peminjaman_baru()
RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE aktif boolean; sisa integer;
BEGIN
  IF NEW.status_pinjam <> 'DIPINJAM' THEN
    RAISE EXCEPTION 'New transactions must be active loans; import historical data before installing triggers';
  END IF;
  SELECT status_aktif INTO aktif FROM anggota WHERE nrp=NEW.anggota_nrp FOR UPDATE;
  IF NOT FOUND OR NOT aktif THEN RAISE EXCEPTION 'Member is not active'; END IF;
  IF EXISTS (SELECT 1 FROM denda d JOIN peminjaman p ON p.id_pinjam=d.peminjaman_id_pinjam
         WHERE p.anggota_nrp=NEW.anggota_nrp AND d.status_bayar='BELUM_LUNAS') THEN
    RAISE EXCEPTION 'Member has unpaid fines';
  END IF;
  SELECT count(*) INTO sisa FROM peminjaman
      WHERE anggota_nrp=NEW.anggota_nrp AND status_pinjam='DIPINJAM';
  IF sisa>=3 THEN RAISE EXCEPTION 'Maximum three active loans'; END IF;
  UPDATE buku SET stok=stok-1, waktu_update_stok=CURRENT_TIMESTAMP,
      keterangan_update='Loan registered'
      WHERE isbn=NEW.buku_isbn AND stok>0;
  IF NOT FOUND THEN RAISE EXCEPTION 'Book is unavailable'; END IF;
  RETURN NEW;
END; $$;
CREATE TRIGGER trg_before_insert_peminjaman BEFORE INSERT ON peminjaman
FOR EACH ROW EXECUTE FUNCTION validasi_peminjaman_baru();

CREATE OR REPLACE FUNCTION validasi_perubahan_peminjaman()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF OLD.anggota_nrp<>NEW.anggota_nrp OR OLD.buku_isbn<>NEW.buku_isbn
 OR OLD.tanggal_pinjam<>NEW.tanggal_pinjam OR OLD.tanggal_batas_kembali<>NEW.tanggal_batas_kembali
 THEN RAISE EXCEPTION 'Loan identity and loan period are immutable'; END IF;
 IF OLD.status_pinjam='DIKEMBALIKAN' AND (
   NEW.status_pinjam<>OLD.status_pinjam OR NEW.tanggal_kembali_aktual IS DISTINCT FROM OLD.tanggal_kembali_aktual)
 THEN RAISE EXCEPTION 'Returned loan cannot be reopened or re-dated'; END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER trg_before_update_peminjaman BEFORE UPDATE ON peminjaman
FOR EACH ROW EXECUTE FUNCTION validasi_perubahan_peminjaman();

CREATE OR REPLACE FUNCTION setelah_pengembalian()
RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE hari integer;
BEGIN
  IF OLD.status_pinjam='DIPINJAM' AND NEW.status_pinjam='DIKEMBALIKAN' THEN
    PERFORM 1 FROM anggota WHERE nrp=NEW.anggota_nrp FOR UPDATE;
    UPDATE buku SET stok=stok+1, waktu_update_stok=CURRENT_TIMESTAMP,
      keterangan_update='Returned loan #'||NEW.id_pinjam WHERE isbn=NEW.buku_isbn;
    hari := greatest(NEW.tanggal_kembali_aktual-NEW.tanggal_batas_kembali,0);
    IF hari>0 THEN
      INSERT INTO denda (jumlah_denda,tanggal_denda,status_bayar,peminjaman_id_pinjam,admin_id_admin)
      VALUES (hari*1000, NEW.tanggal_kembali_aktual,'BELUM_LUNAS',NEW.id_pinjam,NEW.admin_id_admin);
    END IF;
  END IF;
  RETURN NEW;
END; $$;
CREATE TRIGGER trg_after_update_peminjaman AFTER UPDATE ON peminjaman
FOR EACH ROW EXECUTE FUNCTION setelah_pengembalian();

CREATE OR REPLACE FUNCTION perbarui_status_anggota()
RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_nrp char(10); total numeric;
BEGIN
  SELECT anggota_nrp INTO STRICT v_nrp FROM peminjaman WHERE id_pinjam=NEW.peminjaman_id_pinjam;
  PERFORM 1 FROM anggota WHERE nrp=v_nrp FOR UPDATE;
  SELECT coalesce(sum(d.jumlah_denda),0) INTO total FROM denda d
    JOIN peminjaman p ON p.id_pinjam=d.peminjaman_id_pinjam
    WHERE p.anggota_nrp=v_nrp AND d.status_bayar='BELUM_LUNAS';
  IF total>50000 THEN
    UPDATE anggota SET status_aktif=false WHERE nrp=v_nrp;
  ELSIF TG_OP='UPDATE' THEN
    IF OLD.status_bayar='BELUM_LUNAS' AND NEW.status_bayar='LUNAS' THEN
      UPDATE anggota SET status_aktif=true WHERE nrp=v_nrp;
    END IF;
  END IF;
  RETURN NEW;
END; $$;
CREATE TRIGGER trg_after_insert_denda AFTER INSERT ON denda
FOR EACH ROW EXECUTE FUNCTION perbarui_status_anggota();
CREATE TRIGGER trg_after_update_denda AFTER UPDATE OF status_bayar ON denda
FOR EACH ROW EXECUTE FUNCTION perbarui_status_anggota();

CREATE OR REPLACE PROCEDURE proses_peminjaman(p_nrp char(10),p_isbn varchar,p_id_admin integer,p_tanggal date DEFAULT CURRENT_DATE)
LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO peminjaman(tanggal_pinjam,tanggal_batas_kembali,buku_isbn,anggota_nrp,admin_id_admin)
    VALUES(p_tanggal,p_tanggal+14,p_isbn,p_nrp,p_id_admin);
END; $$;

CREATE OR REPLACE PROCEDURE proses_pengembalian(p_id_pinjam integer,p_id_admin integer,p_tanggal date DEFAULT CURRENT_DATE)
LANGUAGE plpgsql AS $$
BEGIN
  UPDATE peminjaman SET status_pinjam='DIKEMBALIKAN', tanggal_kembali_aktual=p_tanggal,
    admin_id_admin=p_id_admin, waktu_transaksi=CURRENT_TIMESTAMP,catatan_aksi='Pengembalian'
    WHERE id_pinjam=p_id_pinjam AND status_pinjam='DIPINJAM';
  IF NOT FOUND THEN RAISE EXCEPTION 'Active loan not found'; END IF;
END; $$;

CREATE OR REPLACE PROCEDURE pengembalian_paksa_massal(p_batas_hari integer DEFAULT 30,p_id_admin integer DEFAULT NULL)
LANGUAGE plpgsql AS $$
DECLARE jumlah integer;
BEGIN
  p_batas_hari := coalesce(p_batas_hari,30);
  IF p_batas_hari<0 THEN RAISE EXCEPTION 'Threshold must be non-negative'; END IF;
  UPDATE peminjaman SET status_pinjam='DIKEMBALIKAN', tanggal_kembali_aktual=CURRENT_DATE,
    admin_id_admin=coalesce(p_id_admin,admin_id_admin),waktu_transaksi=CURRENT_TIMESTAMP,
    catatan_aksi='Pengembalian paksa: terlambat > '||p_batas_hari||' hari'
    WHERE status_pinjam='DIPINJAM' AND hitung_hari_terlambat(id_pinjam)>p_batas_hari;
  GET DIAGNOSTICS jumlah=ROW_COUNT;
  RAISE NOTICE '% loans processed',jumlah;
END; $$;

CREATE OR REPLACE PROCEDURE proses_pembayaran_denda(p_id_denda integer,p_id_admin integer)
LANGUAGE plpgsql AS $$
DECLARE v_nrp char(10);
BEGIN
  SELECT p.anggota_nrp INTO v_nrp FROM denda d JOIN peminjaman p ON p.id_pinjam=d.peminjaman_id_pinjam
       WHERE d.id_denda=p_id_denda;
  IF NOT FOUND THEN RAISE EXCEPTION 'Fine not found'; END IF;
  PERFORM 1 FROM anggota WHERE nrp=v_nrp FOR UPDATE;
  UPDATE denda SET status_bayar='LUNAS',tanggal_bayar=CURRENT_DATE,admin_id_admin=p_id_admin
    WHERE id_denda=p_id_denda AND status_bayar='BELUM_LUNAS';
  IF NOT FOUND THEN RAISE EXCEPTION 'Fine already paid'; END IF;
END; $$;
