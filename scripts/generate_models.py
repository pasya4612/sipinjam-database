"""Create an editable three-page diagrams.net file from the reconstructed models."""
from pathlib import Path
from xml.etree.ElementTree import Element,SubElement,indent,ElementTree
import html

root=Path(__file__).resolve().parents[1]
file=Element("mxfile",{"host":"app.diagrams.net","version":"24.7.0","type":"device","compressed":"false"})

concept={
 "Kategori":["id_kategori","nama_kategori","deskripsi"],
 "Buku":["isbn","judul","penulis","tahun_terbit","stok"],
 "Anggota":["nrp","nama","jurusan","email","tanggal_daftar","status_aktif"],
 "Peminjaman":["id_pinjam","tanggal_pinjam","tanggal_batas_kembali","tanggal_kembali_aktual","status_pinjam"],
 "Admin":["id_admin","nama_admin","email_admin","username","password"],
 "Denda":["id_denda","jumlah_denda","tanggal_denda","status_bayar","tanggal_bayar"]
}
physical={
 "kategori":["PK id_kategori : integer","UQ nama_kategori : varchar(50)","deskripsi : text"],
 "buku":["PK isbn : varchar(17)","judul : varchar(150)","penulis : varchar(100)","tahun_terbit : integer","stok : integer (>= 0)","waktu_update_stok : timestamptz","keterangan_update : text"],
 "kategori_buku":["PK/FK kategori_id_kategori : integer","PK/FK buku_isbn : varchar(17)"],
 "anggota":["PK nrp : char(10)","nama : varchar(50)","jurusan : varchar(50)","UQ email : varchar(100)","tanggal_daftar : date","status_aktif : boolean"],
 "peminjaman":["PK id_pinjam : integer","tanggal_pinjam : date","tanggal_batas_kembali : date","tanggal_kembali_aktual : date (nullable)","status_pinjam : varchar(20)","FK buku_isbn : varchar(17)","FK anggota_nrp : char(10)","FK admin_id_admin : integer","waktu_transaksi : timestamptz","catatan_aksi : text"],
 "admin":["PK id_admin : integer","nama_admin : varchar(50)","UQ email_admin : varchar(100)","UQ username : varchar(50)","password : varchar(255)"],
 "denda":["PK id_denda : integer","jumlah_denda : numeric(10,2)","tanggal_denda : date","status_bayar : varchar(20)","tanggal_bayar : date (nullable)","FK/UQ peminjaman_id_pinjam : integer","FK admin_id_admin : integer"]
}
crels=[("Kategori","Buku","M:N • classifies"),("Anggota","Peminjaman","1:N • borrows"),("Buku","Peminjaman","1:N • loaned"),("Admin","Peminjaman","1:N • processes"),("Peminjaman","Denda","1:0..1 • incurs"),("Admin","Denda","1:N • verifies")]
prels=[("kategori","kategori_buku","1:N"),("buku","kategori_buku","1:N"),("buku","peminjaman","1:N"),("anggota","peminjaman","1:N"),("admin","peminjaman","1:N"),("peminjaman","denda","1:0..1"),("admin","denda","1:N")]

def page(name,entities,rels, show_attributes=True):
    d=SubElement(file,"diagram",{"name":name,"id":name.replace(" ","-")})
    m=SubElement(d,"mxGraphModel",{"dx":"1200","dy":"800","grid":"1","gridSize":"10","guides":"1","page":"1","pageScale":"1","pageWidth":"1400","pageHeight":"1050"})
    r=SubElement(m,"root");SubElement(r,"mxCell",{"id":"0"});SubElement(r,"mxCell",{"id":"1","parent":"0"})
    title=SubElement(r,"mxCell",{"id":"title","value":f"SiPinjam — {name}","style":"text;html=1;fontSize=26;fontStyle=1;align=left;verticalAlign=middle;fontColor=#243A4A;","vertex":"1","parent":"1"})
    SubElement(title,"mxGeometry",{"x":"40","y":"20","width":"1000","height":"50","as":"geometry"})
    coords={"kategori":(40,130),"kategori_buku":(40,350),"buku":(40,610),"anggota":(440,130),"peminjaman":(440,420),"admin":(930,350),"denda":(930,660)}
    for table,attrs in entities.items():
        key=table.lower()
        x,y=coords[key]
        if key=="buku" and "kategori_buku" not in entities:y=440
        height=50+22*len(attrs) if show_attributes else 82
        width=330 if key in ("peminjaman","kategori_buku","denda") else 290
        values=f"<div style='background:#243a4a;color:white;padding:9px;font-weight:bold;text-align:center'>{html.escape(table)}</div>"
        if show_attributes:
            values+="<div style='padding:9px;text-align:left;line-height:1.65'>"+ "<br>".join(html.escape(a) for a in attrs)+"</div>"
        else:
            values+="<div style='font-size:12px;padding:8px;text-align:center'>Business entity</div>"
        c=SubElement(r,"mxCell",{"id":table,"value":values,"style":"rounded=1;whiteSpace=wrap;html=1;fillColor=#F4F7F8;strokeColor=#6D8493;verticalAlign=top;spacing=0;fontSize=13;","vertex":"1","parent":"1"})
        SubElement(c,"mxGeometry",{"x":str(x),"y":str(y),"width":str(width),"height":str(height),"as":"geometry"})
    for i,(a,b,label) in enumerate(rels):
        c=SubElement(r,"mxCell",{"id":f"r{i}","value":label,"edge":"1","parent":"1","source":a,"target":b,
          "style":"edgeStyle=orthogonalEdgeStyle;rounded=1;html=1;strokeColor=#435E72;strokeWidth=2;startArrow=none;endArrow=none;labelBackgroundColor=#FFFFFF;fontSize=12;"})
        SubElement(c,"mxGeometry",{"relative":"1","as":"geometry"})
page("ERD",concept,crels,False)
page("Conceptual Data Model",concept,crels)
page("Physical Data Model",physical,prels)
indent(file)
ElementTree(file).write(root/"models"/"SiPinjam.drawio",encoding="utf-8",xml_declaration=True)
print("Created editable ERD, CDM and PDM in SiPinjam.drawio")
