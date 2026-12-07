-- Library Management System: role-based access control.
-- Run as the trusted database/object owner with CREATEROLE (or a superuser).
\pset pager off
BEGIN;
-- Group roles have no login credentials; assign them to individual login roles separately.
DO $$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname='library_admin') THEN CREATE ROLE library_admin NOLOGIN; END IF;
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname='librarian') THEN CREATE ROLE librarian NOLOGIN; END IF;
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname='library_reader') THEN CREATE ROLE library_reader NOLOGIN; END IF;
END $$;
-- Remove public access to application objects and default function execution.
REVOKE ALL ON SCHEMA library FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA library FROM PUBLIC, library_admin, librarian, library_reader;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA library FROM PUBLIC, library_admin, librarian, library_reader;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA library FROM PUBLIC, library_admin, librarian, library_reader;
ALTER DEFAULT PRIVILEGES IN SCHEMA library REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;
-- The global default must also be revoked for future functions created by this owner.
ALTER DEFAULT PRIVILEGES REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;
GRANT CONNECT ON DATABASE library_management TO library_admin, librarian, library_reader;
GRANT USAGE ON SCHEMA library TO library_admin, librarian, library_reader;
-- A restricted catalog exposes no member or loan identifiers.
CREATE OR REPLACE VIEW library.book_catalog AS
SELECT b.book_id, b.title, b.isbn, cat.name AS category,
       COUNT(c.copy_id) AS total_copies,
       COUNT(c.copy_id) FILTER (WHERE c.condition='good' AND NOT EXISTS
          (SELECT 1 FROM library.loans l WHERE l.copy_id=c.copy_id AND l.return_date IS NULL)) AS available_copies
FROM library.books b JOIN library.categories cat ON cat.category_id=b.category_id
LEFT JOIN library.book_copies c ON c.book_id=b.book_id
GROUP BY b.book_id, b.title, b.isbn, cat.name;
-- Functions run with the trusted owner's permissions; fix search_path to prevent shadowing.
ALTER FUNCTION library.borrow_book(integer,integer) SECURITY DEFINER;
ALTER FUNCTION library.borrow_book(integer,integer) SET search_path TO pg_catalog, pg_temp;
ALTER FUNCTION library.return_book(integer) SECURITY DEFINER;
ALTER FUNCTION library.return_book(integer) SET search_path TO pg_catalog, pg_temp;
ALTER FUNCTION library.pay_fine(integer) SECURITY DEFINER;
ALTER FUNCTION library.pay_fine(integer) SET search_path TO pg_catalog, pg_temp;
ALTER FUNCTION library.get_available_copies(integer) SECURITY DEFINER;
ALTER FUNCTION library.get_available_copies(integer) SET search_path TO pg_catalog, pg_temp;
-- Admin is a data administrator, not an object owner or superuser.
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA library TO library_admin;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA library TO library_admin;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA library TO library_admin;
-- Librarians may read operational records, but loan/fine writes go through functions.
GRANT SELECT ON ALL TABLES IN SCHEMA library TO librarian;
GRANT INSERT, UPDATE ON library.authors, library.categories, library.books, library.book_copies, library.members TO librarian;
GRANT INSERT ON library.book_authors TO librarian;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA library TO librarian;
GRANT EXECUTE ON FUNCTION library.borrow_book(integer,integer), library.return_book(integer), library.pay_fine(integer), library.calculate_fine(integer,date), library.get_available_copies(integer) TO librarian;
-- Readers can see the catalog and available copies only.
GRANT SELECT ON library.book_catalog TO library_reader;
GRANT EXECUTE ON FUNCTION library.get_available_copies(integer) TO library_reader;
COMMIT;
-- Verify effective privileges without switching roles.
SELECT r AS role_name,
 has_table_privilege(r,'library.book_catalog','SELECT') AS catalog_read,
 has_table_privilege(r,'library.members','SELECT') AS members_read,
 has_table_privilege(r,'library.loans','INSERT') AS direct_loan_insert,
 has_table_privilege(r,'library.fines','UPDATE') AS direct_fine_update,
 has_function_privilege(r,'library.borrow_book(integer,integer)','EXECUTE') AS borrow_execute
FROM unnest(ARRAY['library_admin','librarian','library_reader']) AS t(r);
-- Interactive role tests (run as superuser or a login allowed to SET ROLE):
-- SET ROLE library_reader;
-- SELECT * FROM library.book_catalog; -- succeeds
-- SELECT * FROM library.members; -- expected permission denied
-- RESET ROLE;
-- SET ROLE librarian;
-- SELECT * FROM library.get_available_copies(); -- succeeds
-- UPDATE library.loans SET return_date=CURRENT_DATE WHERE false; -- expected permission denied
-- RESET ROLE;
-- Assign roles to existing individual login accounts as needed, e.g.:
-- GRANT librarian TO your_librarian_login;
-- Do not grant admin or owner membership to ordinary users.
-- Existing role memberships and privileges outside library schema are not changed.
