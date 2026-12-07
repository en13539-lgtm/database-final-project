-- Library Management System: Advanced SQL Queries
-- Read-only analytical reports; no sample records are modified.
\pset pager off
SET search_path TO library, public;

-- 1. INNER JOIN: list books and their authors.
SELECT b.title, a.first_name, a.last_name
FROM books b JOIN book_authors ba USING (book_id)
JOIN authors a USING (author_id) ORDER BY b.title;

-- 2. LEFT JOIN: include members who have never borrowed a book.
SELECT m.member_id, m.first_name, m.last_name, COUNT(l.loan_id) AS total_loans
FROM members m LEFT JOIN loans l USING (member_id)
GROUP BY m.member_id ORDER BY total_loans DESC;

-- 3. RIGHT JOIN: include categories without books.
SELECT c.name, b.title FROM books b RIGHT JOIN categories c USING (category_id)
ORDER BY c.name, b.title;

-- 4. FULL OUTER JOIN: compare loan and fine records, preserving unmatched rows.
-- The foreign key prevents orphan fines, so unmatched rows can only be loans.
SELECT l.loan_id, f.fine_id, f.amount
FROM loans l FULL OUTER JOIN fines f ON l.loan_id = f.loan_id;

-- 5. Aggregate functions: summarize fines.
SELECT COUNT(*) AS fine_count, SUM(amount) AS total_fines,
       AVG(amount) AS average_fine, MIN(amount) AS minimum_fine,
       MAX(amount) AS maximum_fine,
       COALESCE(SUM(amount) FILTER (WHERE paid_at IS NULL), 0) AS unpaid_fines
FROM fines;

-- 6. GROUP BY: count physical copies per title.
SELECT b.book_id, b.title, COUNT(bc.copy_id) AS total_copies
FROM books b LEFT JOIN book_copies bc USING (book_id)
GROUP BY b.book_id ORDER BY total_copies DESC, b.title;

-- 7. GROUP BY: count books per category.
SELECT c.name, COUNT(b.book_id) AS total_books
FROM categories c LEFT JOIN books b USING (category_id)
GROUP BY c.category_id ORDER BY total_books DESC;

-- 8. HAVING: find members with more than one historical or active loan.
SELECT m.member_id, m.first_name, m.last_name, COUNT(*) AS total_loans
FROM members m JOIN loans l USING (member_id)
GROUP BY m.member_id HAVING COUNT(*) > 1 ORDER BY total_loans DESC;

-- 9. Scalar subquery: find fines above the average fine amount.
SELECT fine_id, amount FROM fines WHERE amount > (SELECT AVG(amount) FROM fines);

-- 10. Correlated subquery: find titles that have never been borrowed.
SELECT b.book_id, b.title FROM books b
WHERE NOT EXISTS (SELECT 1 FROM book_copies bc JOIN loans l USING (copy_id)
                  WHERE bc.book_id = b.book_id);

-- 11. EXISTS and NOT EXISTS: titles with at least one usable, unborrowed copy.
SELECT b.book_id, b.title FROM books b
WHERE EXISTS (SELECT 1 FROM book_copies bc WHERE bc.book_id = b.book_id
              AND bc.condition = 'good'
              AND NOT EXISTS (SELECT 1 FROM loans l WHERE l.copy_id = bc.copy_id
                              AND l.return_date IS NULL));

-- 12. CASE: classify loans using their dates.
SELECT loan_id, loan_date, due_date, return_date,
       CASE WHEN return_date IS NOT NULL THEN 'Returned'
            WHEN due_date < CURRENT_DATE THEN 'Overdue'
            ELSE 'Active' END AS loan_status
FROM loans ORDER BY loan_id;

-- 13. CTE: summarize available copies by book.
WITH available_copies AS (
    SELECT bc.book_id, COUNT(*) AS available_count FROM book_copies bc
    WHERE bc.condition = 'good' AND NOT EXISTS (
        SELECT 1 FROM loans l WHERE l.copy_id = bc.copy_id AND l.return_date IS NULL)
    GROUP BY bc.book_id
)
SELECT b.title, COALESCE(ac.available_count, 0) AS available_count
FROM books b LEFT JOIN available_copies ac USING (book_id)
ORDER BY available_count DESC, b.title;

-- 14. Window function: rank titles by number of loans, including ties.
WITH popularity AS (
    SELECT b.book_id, b.title, COUNT(l.loan_id) AS total_loans
    FROM books b LEFT JOIN book_copies bc USING (book_id)
    LEFT JOIN loans l USING (copy_id) GROUP BY b.book_id
)
SELECT title, total_loans, DENSE_RANK() OVER (ORDER BY total_loans DESC) AS popularity_rank
FROM popularity ORDER BY popularity_rank, title;

-- 15. STRING_AGG: combine author names into a display value, not stored data.
SELECT b.title, STRING_AGG(a.first_name || ' ' || a.last_name, ', '
                          ORDER BY a.last_name, a.first_name) AS authors
FROM books b LEFT JOIN book_authors ba USING (book_id)
LEFT JOIN authors a USING (author_id) GROUP BY b.book_id ORDER BY b.title;

-- 16. Verification: sample totals should remain unchanged.
SELECT (SELECT COUNT(*) FROM books) AS books,
       (SELECT COUNT(*) FROM members) AS members,
       (SELECT COUNT(*) FROM loans) AS loans,
       (SELECT SUM(amount) FROM fines) AS total_fines;
