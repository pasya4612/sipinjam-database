"""Recreate the report's seven CSV files using synthetic, deterministic records."""
from pathlib import Path
from datetime import date, timedelta
import csv

OUT = Path(__file__).resolve().parents[1] / "data"
OUT.mkdir(exist_ok=True)
BASE = date(2025, 1, 1)
def save(name, columns, rows):
    with (OUT / f"{name}.csv").open("w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow(columns)
        writer.writerows(rows)

def nrp(i): return f"DEMO{i:06d}"
def isbn(i): return f"978{i:010d}"
def day(i): return BASE + timedelta(days=i % 365)
def stamp(d): return f"{d.isoformat()}T09:00:00+00:00"
def loan_date(i): return day(i)
def closed(i): return i <= 1736 or i % 5 != 1
def late(i): return 1 + (i * 7 % 65) if i <= 1736 else 0
def paid(i): return i % 3 == 0

save("kategori", ["id_kategori","nama_kategori","deskripsi"],
     [(i,f"Category {i:02d}",f"Synthetic category {i}") for i in range(1,51)])
save("admin", ["id_admin","nama_admin","email_admin","username","password"],
     [(i,f"Demo Admin {i}",f"admin{i}@example.invalid",f"admin{i}","DISABLED_DEMO_ACCOUNT") for i in range(1,101)])
save("anggota", ["nrp","nama","jurusan","email","tanggal_daftar","status_aktif"],
     [(nrp(i),f"Demo Member {i}",["Informatics","Engineering","Statistics"][i%3],
       f"member{i}@example.invalid",BASE, str(not (i<=1736 and not paid(i) and late(i)*1000>50000)).lower())
      for i in range(1,10001)])
save("buku", ["isbn","judul","penulis","tahun_terbit","stok","waktu_update_stok","keterangan_update"],
     [(isbn(i), f"{'Data' if i%8==0 else 'Research'} Handbook {i}",f"Demo Author {i%200}",
       1995+i%30, 5 if closed(i) else 4,stamp(day(i)),"Synthetic initial snapshot") for i in range(1,10001)])
save("kategori_buku", ["kategori_id_kategori","buku_isbn"],
     [(1+((i-1)%50),isbn(i)) for i in range(1,10001)])
save("peminjaman", ["id_pinjam","tanggal_pinjam","tanggal_batas_kembali","tanggal_kembali_aktual",
                    "status_pinjam","buku_isbn","anggota_nrp","admin_id_admin","waktu_transaksi","catatan_aksi"],
     [(i, loan_date(i),loan_date(i)+timedelta(days=14),
       loan_date(i)+timedelta(days=14+late(i)) if closed(i) else "",
       "DIKEMBALIKAN" if closed(i) else "DIPINJAM",isbn(i),nrp(i),1+i%100,
       stamp(loan_date(i)),"Historical synthetic loan") for i in range(1,10001)])
save("denda", ["id_denda","jumlah_denda","tanggal_denda","status_bayar","tanggal_bayar",
               "peminjaman_id_pinjam","admin_id_admin"],
     [(i,late(i)*1000,loan_date(i)+timedelta(days=14+late(i)),
       "LUNAS" if paid(i) else "BELUM_LUNAS",
       loan_date(i)+timedelta(days=15+late(i)) if paid(i) else "",
       i,1+i%100) for i in range(1,1737)])
print("Generated 7 CSV files: 50 categories, 100 admins, 10,000 members/books/category links/loans, 1,736 fines.")
