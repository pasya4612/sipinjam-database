CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE INDEX IF NOT EXISTS idx_peminjaman_nrp_status ON peminjaman(anggota_nrp,status_pinjam);
CREATE INDEX IF NOT EXISTS idx_buku_judul_trgm ON buku USING gin(judul gin_trgm_ops);
CREATE INDEX IF NOT EXISTS idx_denda_status_jumlah ON denda(status_bayar,jumlah_denda);
CREATE INDEX IF NOT EXISTS idx_peminjaman_tanggal ON peminjaman(tanggal_pinjam);
-- Q5 uses the leading kategori_id_kategori in kategori_buku's composite PK.
ANALYZE;
