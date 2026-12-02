-- Five query scenarios from chapter V / VII. Synthetic identifiers.
-- 1. Active loans by member
SELECT p.id_pinjam,a.nrp,a.nama,b.judul,p.tanggal_pinjam,p.tanggal_batas_kembali
FROM peminjaman p JOIN anggota a ON a.nrp=p.anggota_nrp JOIN buku b ON b.isbn=p.buku_isbn
WHERE p.anggota_nrp='DEMO001741' AND p.status_pinjam='DIPINJAM';

-- 2. Title search
SELECT isbn,judul,penulis,tahun_terbit,stok FROM buku
WHERE judul ILIKE '%Data%' ORDER BY judul;

-- 3. Outstanding fines at or above Rp40,000
SELECT d.id_denda,a.nrp,a.nama,d.jumlah_denda,d.tanggal_denda,d.status_bayar
FROM denda d JOIN peminjaman p ON p.id_pinjam=d.peminjaman_id_pinjam
JOIN anggota a ON a.nrp=p.anggota_nrp
WHERE d.status_bayar='BELUM_LUNAS' AND d.jumlah_denda>=40000 ORDER BY d.jumlah_denda DESC;

-- 4. Loans by period
SELECT p.id_pinjam,a.nama,b.judul,p.tanggal_pinjam,p.tanggal_batas_kembali,p.status_pinjam
FROM peminjaman p JOIN anggota a ON a.nrp=p.anggota_nrp JOIN buku b ON b.isbn=p.buku_isbn
WHERE p.tanggal_pinjam BETWEEN DATE '2025-06-01' AND DATE '2025-06-30' ORDER BY p.tanggal_pinjam;

-- 5. Books by category
SELECT k.nama_kategori,b.isbn,b.judul,b.penulis,b.stok
FROM kategori k JOIN kategori_buku kb ON kb.kategori_id_kategori=k.id_kategori
JOIN buku b ON b.isbn=kb.buku_isbn WHERE kb.kategori_id_kategori=10 ORDER BY b.judul;
