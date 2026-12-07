#!/usr/bin/env bash
# Library Management System: CSV export/import and backup/recovery.
# Should run from the project root using the database owner (with CREATEDB).
set -euo pipefail
umask 077
SOURCE=library_management
TARGET=library_management_restore
OUT=backups
mkdir -p "$OUT"
# Refuse to overwrite an existing restore database.
if [[ $(psql -X -d "$SOURCE" -At -v ON_ERROR_STOP=1 -c "SELECT count(*) FROM pg_database WHERE datname='$TARGET'") != 0 ]]; then
  echo "Restore database already exists; choose a fresh target or remove it manually after inspection." >&2
  exit 1
fi
# Export a non-sensitive book catalog to a local CSV file.
# Import into a temporary staging table in the same session; no persistent changes.
psql -X -d "$SOURCE" -v ON_ERROR_STOP=1 <<'SQL'
\copy (SELECT book_id, title, isbn FROM library.books ORDER BY book_id) TO 'backups/books.csv' WITH (FORMAT csv, HEADER true)
CREATE TEMP TABLE books_import (book_id integer, title varchar(255), isbn varchar(13));
\copy books_import FROM 'backups/books.csv' WITH (FORMAT csv, HEADER true)
SELECT count(*) AS imported_books FROM books_import;
SELECT NOT EXISTS (SELECT book_id,title,isbn FROM books_import EXCEPT SELECT book_id,title,isbn FROM library.books) AND NOT EXISTS (SELECT book_id,title,isbn FROM library.books EXCEPT SELECT book_id,title,isbn FROM books_import) AS csv_matches;
SQL
# Plain SQL backup is human-readable; custom archive supports selective restore.
pg_dump --format=plain --file="$OUT/library_management.sql" "$SOURCE"
pg_dump --format=custom --file="$OUT/library_management.dump" "$SOURCE"
pg_restore --list "$OUT/library_management.dump" > "$OUT/archive_contents.txt"
# Restore into a fresh database. Existing cluster roles must be available.
createdb -T template0 "$TARGET"
pg_restore --exit-on-error --single-transaction --dbname="$TARGET" "$OUT/library_management.dump"
# Compare deterministic logical snapshots, including table contents and object metadata.
# Stop application writes during backup and verification for a meaningful comparison.
for DB in "$SOURCE" "$TARGET"; do
  psql -X -At -d "$DB" -v ON_ERROR_STOP=1 <<'SQL' > "$OUT/$DB.verify.txt"
SELECT 'authors',count(*),md5(coalesce(string_agg(to_jsonb(t)::text,E'\n' ORDER BY author_id),'')) FROM library.authors t;
SELECT 'categories',count(*),md5(coalesce(string_agg(to_jsonb(t)::text,E'\n' ORDER BY category_id),'')) FROM library.categories t;
SELECT 'members',count(*),md5(coalesce(string_agg(to_jsonb(t)::text,E'\n' ORDER BY member_id),'')) FROM library.members t;
SELECT 'books',count(*),md5(coalesce(string_agg(to_jsonb(t)::text,E'\n' ORDER BY book_id),'')) FROM library.books t;
SELECT 'book_authors',count(*),md5(coalesce(string_agg(to_jsonb(t)::text,E'\n' ORDER BY book_id,author_id),'')) FROM library.book_authors t;
SELECT 'book_copies',count(*),md5(coalesce(string_agg(to_jsonb(t)::text,E'\n' ORDER BY copy_id),'')) FROM library.book_copies t;
SELECT 'loans',count(*),md5(coalesce(string_agg(to_jsonb(t)::text,E'\n' ORDER BY loan_id),'')) FROM library.loans t;
SELECT 'fines',count(*),md5(coalesce(string_agg(to_jsonb(t)::text,E'\n' ORDER BY fine_id),'')) FROM library.fines t;
SELECT indexname,indexdef FROM pg_indexes WHERE schemaname='library' ORDER BY indexname;
SELECT p.oid::regprocedure::text,md5(pg_get_functiondef(p.oid)),p.proacl::text FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='library' AND p.prokind='f' ORDER BY 1;
SELECT table_name,grantee,privilege_type FROM information_schema.table_privileges WHERE table_schema='library' ORDER BY 1,2,3;
SELECT table_name,view_definition FROM information_schema.views WHERE table_schema='library' ORDER BY 1;
SQL
done
diff -u "$OUT/$SOURCE.verify.txt" "$OUT/$TARGET.verify.txt"
echo 'PASS: original and restored verification snapshots match.'
# Optional manual cleanup after inspecting the restored database:
# dropdb library_management_restore
