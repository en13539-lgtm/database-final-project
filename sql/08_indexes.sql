-- Library Management System: Indexing and Performance
-- Run using psql against library_management.
\pset pager off
SET search_path TO library, public;
BEGIN;
-- B-tree index for exact title searches and ordering.
CREATE INDEX IF NOT EXISTS idx_books_title ON books(title);
-- Index foreign keys to support joins and filtering.
CREATE INDEX IF NOT EXISTS idx_books_category ON books(category_id);
CREATE INDEX IF NOT EXISTS idx_book_authors_author ON book_authors(author_id);
CREATE INDEX IF NOT EXISTS idx_book_copies_book ON book_copies(book_id);
-- Composite index for member borrowing history.
CREATE INDEX IF NOT EXISTS idx_loans_member_date ON loans(member_id, loan_date);
-- Partial index for overdue-loan searches; only open loans are indexed.
CREATE INDEX IF NOT EXISTS idx_loans_active_due_date ON loans(due_date) WHERE return_date IS NULL;
-- Partial index for unpaid fines (illustrative; loan_id is already unique).
CREATE INDEX IF NOT EXISTS idx_fines_unpaid ON fines(loan_id) WHERE paid_at IS NULL;
-- Expression index for case-insensitive email lookups.
CREATE INDEX IF NOT EXISTS idx_members_lower_email ON members(LOWER(email));
COMMIT;
-- Refresh planner statistics.
ANALYZE books;
ANALYZE book_authors;
ANALYZE book_copies;
ANALYZE loans;
ANALYZE fines;
ANALYZE members;
-- Inspect actual execution plans, including buffer usage.
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM books WHERE title = '1984';
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM loans WHERE member_id = 1 ORDER BY loan_date DESC;
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM loans WHERE return_date IS NULL AND due_date < CURRENT_DATE;
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM members WHERE LOWER(email) = 'demo@example.com';
-- Controlled benchmark: use identical data and query before and after indexing.
-- The temporary table is automatically removed at commit.
BEGIN;
CREATE TEMP TABLE benchmark_books (title TEXT NOT NULL, publication_year INTEGER) ON COMMIT DROP;
INSERT INTO benchmark_books SELECT 'Book ' || n, 1900 + n % 126 FROM generate_series(1,100000) AS g(n);
ANALYZE benchmark_books;
\echo 'BEFORE: no index'
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM benchmark_books WHERE title = 'Book 50000';
CREATE INDEX benchmark_books_title_idx ON benchmark_books(title);
ANALYZE benchmark_books;
\echo 'AFTER: B-tree index'
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM benchmark_books WHERE title = 'Book 50000';
COMMIT;
-- Inspect all persistent indexes and their definitions.
SELECT tablename, indexname, indexdef FROM pg_indexes WHERE schemaname = 'library' ORDER BY tablename, indexname;
-- Inspect index sizes and usage counters (counters may update asynchronously).
SELECT relname, indexrelname, idx_scan, pg_size_pretty(pg_relation_size(indexrelid)) AS index_size FROM pg_stat_user_indexes WHERE schemaname = 'library' ORDER BY relname, indexrelname;
-- Verify original sample data remains intact.
SELECT (SELECT COUNT(*) FROM books) AS books, (SELECT COUNT(*) FROM loans) AS loans, (SELECT SUM(amount) FROM fines) AS total_fines;
-- Expected on the original dataset: 12 books, 12 loans, 220.00 KGS.
-- Record actual plans and execution times for the presentation; timings vary.
