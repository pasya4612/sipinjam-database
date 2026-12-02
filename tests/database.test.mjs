import { PGlite } from '@electric-sql/pglite';
import { pg_trgm } from '@electric-sql/pglite/contrib/pg_trgm';
import { readFile, writeFile } from 'node:fs/promises';
import assert from 'node:assert/strict';
const root = new URL('../', import.meta.url);
const read = (path) => readFile(new URL(path,root),'utf8');
const db = await PGlite.create({extensions:{pg_trgm}});
const one = async (q,params=[]) => (await db.query(q,params)).rows[0];
const check = (name, condition) => {assert(condition,name);console.log('PASS:',name)};
const tables = {kategori:50,admin:100,anggota:10000,buku:10000,kategori_buku:10000,peminjaman:10000,denda:1736};
try {
  await db.exec(await read('sql/01_schema.sql'));
  for (const [t,n] of Object.entries(tables)) {
    // Data files contain no quoted delimiters; generator intentionally produces simple CSV.
    const content = await read('data/'+t+'.csv');
    const lines=content.trimEnd().split(/\r?\n/), cols=lines.shift().split(',');
    // Parameterized bulk insertion of the generated historical CSV (including NULLs).
    for (let i=0;i<lines.length;i+=200) {
      const group=lines.slice(i,i+200).map(row=>row.split(',').map(v=>v===''?null:v));
      const values=group.flat(), tuples=group.map((row,j)=>'('+row.map((_,k)=>'$'+(j*cols.length+k+1)).join(',')+')');
      await db.query('INSERT INTO '+t+' ('+cols.join(',')+') VALUES '+tuples.join(','), values);
    }
    check(t+' seed count '+n, Number((await one('SELECT count(*) AS n FROM '+t)).n)===n);
  }
  await db.exec("SELECT setval(pg_get_serial_sequence('peminjaman','id_pinjam'),10000); SELECT setval(pg_get_serial_sequence('denda','id_denda'),1736); ANALYZE");
  const qRaw=await read('sql/04_queries.sql');
  const queries=qRaw.replace(/^--.*$/gm,'').split(';').map(s=>s.trim()).filter(Boolean);
  const plans=[];
  for (const q of queries) {
    const count = (await db.query(q)).rows.length;
    const before=(await db.query('EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) '+q)).rows[0]['QUERY PLAN'][0];
    check('query returns rows: '+q.slice(0,45),count>0);
    plans.push({rows:count,before});
  }
  await db.exec(await read('sql/03_indexes.sql'));
  for (let i=0;i<queries.length;i++){
    plans[i].after=(await db.query('EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) '+queries[i])).rows[0]['QUERY PLAN'][0];
  }
  await writeFile(new URL('docs/benchmark-results.json',root),JSON.stringify({environment:'PGlite embedded PostgreSQL; synthetic data; single run, not production benchmark',queries:plans},null,2)+'\n');
  console.log('PASS: before/after plans for five queries captured');
  await db.exec(await read('sql/02_business_rules.sql'));
  await db.exec("INSERT INTO anggota(nrp,nama,jurusan,email) VALUES ('DEMO999999','Test Member','Informatics','test@example.invalid'); INSERT INTO buku(isbn,judul,penulis,tahun_terbit,stok) VALUES ('TEST-BOOK','Test Book','Demo Author',2025,5),('EMPTY-BOOK','Unavailable','Demo Author',2025,0)");
  await assert.rejects(db.exec("CALL proses_peminjaman('DEMO999999','EMPTY-BOOK',1)"), /unavailable/);
  console.log('PASS: zero stock rejected');
  await db.exec("CALL proses_peminjaman('DEMO999999','TEST-BOOK',1,CURRENT_DATE-54); CALL proses_peminjaman('DEMO999999','TEST-BOOK',1,CURRENT_DATE-44); CALL proses_peminjaman('DEMO999999','TEST-BOOK',1,CURRENT_DATE)");
  check('three active loans and stock decremented',Number((await one("SELECT stok FROM buku WHERE isbn='TEST-BOOK'")).stok)===2);
  await assert.rejects(db.exec("CALL proses_peminjaman('DEMO999999','TEST-BOOK',1)"),/Maximum three/);
  console.log('PASS: fourth active loan rejected');
  const loans=(await db.query("SELECT id_pinjam FROM peminjaman WHERE anggota_nrp='DEMO999999' ORDER BY id_pinjam")).rows;
  check('overdue calculation',Number((await one('SELECT hitung_hari_terlambat($1) AS n',[loans[0].id_pinjam])).n)===40);
  await db.query("CALL proses_pengembalian($1,1)",[loans[0].id_pinjam]);
  check('returned book restored stock',Number((await one("SELECT stok FROM buku WHERE isbn='TEST-BOOK'")).stok)===3);
  check('late return creates fine',Number((await one('SELECT jumlah_denda FROM denda WHERE peminjaman_id_pinjam=$1',[loans[0].id_pinjam])).jumlah_denda)===40000);
  await db.query("CALL proses_pengembalian($1,1)",[loans[1].id_pinjam]);
  check('member auto-blocked above 50,000',(await one("SELECT status_aktif FROM anggota WHERE nrp='DEMO999999'")).status_aktif===false);
  await assert.rejects(db.exec("CALL proses_peminjaman('DEMO999999','TEST-BOOK',1)"),/not active/);
  const fines=(await db.query("SELECT d.id_denda FROM denda d JOIN peminjaman p ON p.id_pinjam=d.peminjaman_id_pinjam WHERE p.anggota_nrp='DEMO999999' ORDER BY d.id_denda")).rows;
  await db.query("CALL proses_pembayaran_denda($1,1)",[fines[0].id_denda]);
  check('auto-unblocked at threshold',(await one("SELECT status_aktif FROM anggota WHERE nrp='DEMO999999'")).status_aktif===true);
  await assert.rejects(db.exec("CALL proses_peminjaman('DEMO999999','TEST-BOOK',1)"),/unpaid fines/);
  console.log('PASS: remaining unpaid fine still prevents new loan');
  await db.query("CALL proses_pembayaran_denda($1,1)",[fines[1].id_denda]);
  await db.query("CALL proses_pengembalian($1,1)",[loans[2].id_pinjam]);
  check('on-time return does not create fine',Number((await one('SELECT count(*) AS n FROM denda WHERE peminjaman_id_pinjam=$1',[loans[2].id_pinjam])).n)===0);
  await assert.rejects(db.query("CALL proses_pengembalian($1,1)",[loans[2].id_pinjam]),/Active loan not found/);
  await db.exec("CALL proses_peminjaman('DEMO999999','TEST-BOOK',1,CURRENT_DATE-80)");
  await db.exec("CALL pengembalian_paksa_massal(45,1)");
  check('mass overdue return processed',Number((await one("SELECT count(*) AS n FROM peminjaman WHERE anggota_nrp='DEMO999999' AND status_pinjam='DIPINJAM'")).n)===0);
  console.log('All database tests passed.');
} finally { await db.close(); }
