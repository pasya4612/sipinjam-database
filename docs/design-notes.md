# Design and evidence

## Source and scope

This repository is a documented reconstruction of the team project **SiPinjam — Sistem Basis Data Perpustakaan Digital**, Manajemen Basis Data, ITS (2026), based on the final group report. It is not a recovery of the original database export.

| Report chapter | Reconstructed artifact |
| --- | --- |
| II–III | Business rules, entity relationships and cardinalities |
| IV | ERD, CDM and PDM in editable diagrams.net format, physical DBML |
| V | PostgreSQL DDL, CSV data, import script, five DML/analytical queries |
| VI | Functions, stored procedures, triggers, regression tests |
| VII | PostgreSQL indexes and five before/after EXPLAIN ANALYZE scenarios |

The report's diagrams were made with Redgate Data Modeler; the original editable project is not available. This repository supplies editable replacements in diagrams.net and DBML. The seven-table physical schema follows the report's final DDL descriptions, including the transaction/stock log columns; the earlier diagram omits those columns.

## Cardinalities

- Kategori and Buku: M:N via kategori_buku; composite PK (category, ISBN).
- Anggota, Buku, Admin to Peminjaman: 1:N each.
- Peminjaman to Denda: 1:0..1, enforced by a unique FK.
- Admin to Denda: 1:N.

## Normalization

Each of the six main tables uses a single identifier. All columns store atomic values, and non-key attributes depend on their respective PK. The junction's composite PK has no non-key attributes. A loan's due date is persisted as a business decision, with a maximum 14-day constraint. The transaction logs are deliberately stored on their owning entities, consistent with the report.

## PostgreSQL-specific reconstruction

Some stored-program explanations in the report use MySQL syntax (DATEDIFF, cursor handlers, ROW_COUNT); the optimization section uses PostgreSQL (ILIKE, pg_trgm, EXPLAIN ANALYZE). This implementation uses PostgreSQL consistently: date subtraction, PL/pgSQL procedures, row-level triggers, and GET DIAGNOSTICS.

The reported forced-return workflow is a simulated administrative closeout, not evidence of physical receipt of a book. A real application should distinguish physical returns from exceptional write-off/closeout.

Demonstration uses the report's automatic unblocking rule after payment when outstanding fines are <= 50,000. Borrowing is still prohibited while any unpaid fine remains. A production implementation should separate administrative suspension from financial suspension; this report uses one active flag.

## Optimization

| Query | Index strategy |
| --- | --- |
| Active loans by member | composite B-tree (anggota_nrp, status_pinjam) |
| Substring title search | GIN trigram (judul gin_trgm_ops) |
| Outstanding fines >= threshold | composite B-tree (status_bayar, jumlah_denda) |
| Loan date range | B-tree (tanggal_pinjam) |
| Books by category | existing composite PK, no redundant index |

Test output is independently measured in embedded PostgreSQL from synthetic data. Query plans depend on data distribution, database settings, and cache; they are not claims of speedup in a production deployment.

## Attribution

Original academic work was a four-person group project. This repository contains a reconstructed, runnable implementation for portfolio presentation based on the group report. It preserves the original team scope; no claims of sole authorship are made.
