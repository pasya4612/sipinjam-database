# SiPinjam — Digital Library Database

Reproducible PostgreSQL implementation of the Digital Library Database group project from Manajemen Basis Data (ITS, 2026).

**Skills:** SQL · PostgreSQL · Database Normalization · Data Modeling · Stored Procedures · Triggers · Query Optimization

## Overview

SiPinjam manages library catalogues, categories, registered members, administrators, loans and overdue fines. The seven-table model uses relational constraints and a many-to-many junction; the business rules are enforced using database routines and triggers.

This is a **reconstruction from the final group report**, not the original submitted source. All supplied data are synthetic (no real students, administrators, passwords or production records).

## Repository contents

- `models/SiPinjam.drawio` — three editable pages: ERD, CDM and PDM. Open using diagrams.net.
- `models/pdm.dbml` — physical DBML source, paste into dbdiagram.io or another DBML editor.
- `models/cdm.dbml` — conceptual DBML representation (draw.io CDM is authoritative for conceptual cardinalities).
- `sql/01_schema.sql` — seven tables, keys, relationships and constraints.
- `data/*.csv` — seven generated historical CSVs with the row counts recorded in the report.
- `sql/00_load_data.psql` — reproducible data import and identity sequence reset.
- `sql/02_business_rules.sql` — borrowing rules, stock changes, forced returns, late fines, billing and status maintenance.
- `sql/03_indexes.sql` — composite, B-tree and GIN trigram indexes.
- `sql/04_queries.sql` — five analytical scenarios.
- `sql/05_benchmark.sql` — before/after EXPLAIN ANALYZE scenarios.
- `tests/database.test.mjs` — test suite against an embedded PostgreSQL engine.
- `docs/design-notes.md` — traceability to report sections, normalization and reconstruction decisions.

## Model

Open `models/SiPinjam.drawio` in [diagrams.net](https://app.diagrams.net). The physical model resolves the book/category M:N relation into a junction table.

## Run in PostgreSQL

Requires PostgreSQL with the bundled pg_trgm extension. Create a NEW local database called `sipinjam_demo` (never run against a database containing real data).

```bash
createdb sipinjam_demo
psql -d sipinjam_demo -v ON_ERROR_STOP=1 -f sql/01_schema.sql
psql -d sipinjam_demo -v ON_ERROR_STOP=1 -f sql/00_load_data.psql
psql -d sipinjam_demo -v ON_ERROR_STOP=1 -f sql/02_business_rules.sql
psql -d sipinjam_demo -v ON_ERROR_STOP=1 -f sql/05_benchmark.sql
psql -d sipinjam_demo -v ON_ERROR_STOP=1 -f sql/03_indexes.sql
psql -d sipinjam_demo -v ON_ERROR_STOP=1 -f sql/05_benchmark.sql
psql -d sipinjam_demo -v ON_ERROR_STOP=1 -f sql/04_queries.sql
```

Load the historical data before the business-rule triggers; thereafter use the stored procedures to create new loans.

## Test without installing a database server

Node.js 20+ and npm:

```bash
npm ci
npm test
```

This uses PGlite (embedded PostgreSQL), loads all seven CSV files, compares query plans, and checks the lending and fine workflows. It writes measured plans to `docs/benchmark-results.json`.

### Data scale

| Table | Synthetic rows |
| --- | ---: |
| kategori | 50 |
| admin | 100 |
| anggota | 10,000 |
| buku | 10,000 |
| kategori_buku | 10,000 |
| peminjaman | 10,000 |
| denda | 1,736 |

Regenerate deterministically with `python scripts/generate_data.py`. These are independent synthetic records, not the group's original dataset.

## Original academic context

Group assignment in Database Management at Institut Teknologi Sepuluh Nopember (ITS), 2026. Original contributions were collaborative; see the accompanying design notes for scope and methodology. This portfolio reconstruction is an educational demonstration, not a production library system.
