-- Library Management System
-- Basic SQL Operations
\pset pager off
SET search_path TO library, public;

-- 1. READ: Retrieve the book catalog.
SELECT book_id, title, isbn, publication_year FROM books ORDER BY book_id;

-- 2. WHERE: Retrieve active members.
SELECT member_id, first_name, last_name FROM members WHERE is_active = TRUE;

-- 3. ORDER BY: Sort books by publication year, newest first.
SELECT title, publication_year FROM books ORDER BY publication_year DESC NULLS LAST, book_id;

-- 4. DISTINCT: Retrieve unique publication years.
SELECT DISTINCT publication_year FROM books ORDER BY publication_year;

-- 5. LIMIT and OFFSET: Retrieve the second page of five books.
SELECT book_id, title FROM books ORDER BY book_id LIMIT 5 OFFSET 5;

-- 6. LIKE: Match inventory numbers beginning with INV.
SELECT inventory_number FROM book_copies WHERE inventory_number LIKE 'INV%';

-- 7. ILIKE: Search book titles without case sensitivity.
SELECT title FROM books WHERE title ILIKE '%the%';

-- 8. BETWEEN: Find books published within an inclusive year range.
SELECT title, publication_year FROM books WHERE publication_year BETWEEN 1900 AND 2026;

-- 9. IN: Find copies that cannot be issued due to their condition.
SELECT copy_id, inventory_number, condition FROM book_copies WHERE condition IN ('damaged', 'lost');

-- 10. IS NULL and AND: Find overdue active loans.
SELECT loan_id, member_id, due_date, CURRENT_DATE - due_date AS days_overdue
FROM loans WHERE return_date IS NULL AND due_date < CURRENT_DATE;

-- 11. IS NOT NULL: Find returned loans.
SELECT loan_id, return_date FROM loans WHERE return_date IS NOT NULL;

-- 12. OR and NOT: Find inactive members or members without a phone number.
SELECT member_id, first_name, last_name FROM members WHERE NOT is_active OR phone IS NULL;

-- 13. CRUD demonstration: Use a transaction to preserve the sample dataset.
BEGIN;

-- CREATE: Register a temporary member. Capture the generated ID in psql.
INSERT INTO members (first_name, last_name, email, phone)
VALUES ('Demo', 'Reader', 'crud-demo@example.invalid', '+996000000000')
RETURNING member_id AS demo_member_id \gset

-- READ: Verify the new member.
SELECT * FROM members WHERE member_id = :demo_member_id;

-- UPDATE: Change the member's phone number and verify the result.
UPDATE members SET phone = '+996000000001'
WHERE member_id = :demo_member_id RETURNING *;

-- DELETE: Remove only the temporary member.
DELETE FROM members WHERE member_id = :demo_member_id RETURNING member_id, email;

-- Verify that the deleted member no longer exists. Expected: 0.
SELECT COUNT(*) AS remaining_demo_members FROM members WHERE member_id = :demo_member_id;

-- Roll back the demonstration as an additional safeguard.
-- Identity sequence values may still advance; existing rows remain unchanged.
ROLLBACK;

-- 14. Final verification: Expected 10 members and 12 loans on the original dataset.
SELECT COUNT(*) AS total_members FROM members;
SELECT COUNT(*) AS total_loans FROM loans;
