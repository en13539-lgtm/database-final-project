-- Library Management System — Sample Data
-- All people, book titles and ISBN-like identifiers below are fictional test data.
-- Relative dates are evaluated when the script is executed.
SET search_path TO library, public;
BEGIN;

-- 1. Categories: demonstrate multi-row INSERT.
INSERT INTO categories (name, description) VALUES
('Fiction','Novels and short stories'), ('Science','Natural sciences'),
('Technology','Computing and engineering'), ('History','Historical studies'),
('Philosophy','Philosophical works');

-- 2. Authors: optional attributes can contain NULL.
INSERT INTO authors (first_name,last_name,birth_date,nationality) VALUES
('Anna','Reed','1980-03-12','British'),('Daniel','Stone','1975-07-21','American'),
('Mira','Lake','1988-05-14','Canadian'),('Alex','River',NULL,'British'),
('Sara','Hill','1982-11-01','Kyrgyz'),('David','Park','1970-04-09','American'),
('Lina','Wood',NULL,'Canadian'),('Omar','Field','1990-02-10','Kyrgyz'),
('Emma','West','1985-08-16','British'),('Noah','Green',NULL,'American');

-- 3. Members: demonstrate defaults, unique emails and boolean values.
INSERT INTO members (first_name,last_name,email,is_active,registration_date) VALUES
('Aida','Test','aida@example.com',TRUE,CURRENT_DATE-180),
('Timur','Test','timur@example.com',TRUE,CURRENT_DATE-180),
('Alina','Test','alina@example.com',TRUE,CURRENT_DATE-180),
('Amir','Test','amir@example.com',TRUE,CURRENT_DATE-180),
('Dana','Test','dana@example.com',TRUE,CURRENT_DATE-180),
('Nika','Test','nika@example.com',TRUE,CURRENT_DATE-180),
('Adam','Test','adam@example.com',TRUE,CURRENT_DATE-180),
('Sofia','Test','sofia@example.com',TRUE,CURRENT_DATE-180),
('Milan','Test','milan@example.com',FALSE,CURRENT_DATE-180),
('Lara','Test','lara@example.com',TRUE,CURRENT_DATE-180);

-- 4. Books: resolve category foreign keys by unique category name.
-- ISBN-like values are synthetic and satisfy the schema's 13-digit format check.
INSERT INTO books (title,isbn,category_id,publication_year,publisher)
SELECT v.title,v.isbn,c.category_id,v.yr,'Demo Press'
FROM (VALUES
('The Quiet City','9780000000001','Fiction',2018),
('Beyond the River','9780000000002','Fiction',2020),
('The Hidden Garden','9780000000003','Fiction',2022),
('Understanding Nature','9780000000004','Science',2019),
('A World of Stars','9780000000005','Science',2021),
('Database Foundations','9780000000006','Technology',2024),
('Computer Networks','9780000000007','Technology',2023),
('Software Design','9780000000008','Technology',2025),
('Cities Through Time','9780000000009','History',2017),
('The Ancient World','9780000000010','History',2016),
('Reason and Freedom','9780000000011','Philosophy',2020),
('Questions of Humanity','9780000000012','Philosophy',2024)
) AS v(title,isbn,category,yr) JOIN categories c ON c.name=v.category;

-- 5. Junction table: link books and authors, including one co-authored book.
INSERT INTO book_authors (book_id,author_id)
SELECT b.book_id,a.author_id FROM (VALUES
('9780000000001','Reed'),('9780000000002','Reed'),('9780000000003','Stone'),
('9780000000004','Lake'),('9780000000005','River'),('9780000000006','Hill'),
('9780000000006','Park'),('9780000000007','Park'),('9780000000008','Wood'),
('9780000000009','Field'),('9780000000010','Field'),('9780000000011','West'),
('9780000000012','Green')) AS v(isbn,surname)
JOIN books b ON b.isbn=v.isbn JOIN authors a ON a.last_name=v.surname;

-- 6. Physical copies: generate two copies per book using generate_series.
-- Inventory numbers are unique; two copies illustrate unavailable conditions.
INSERT INTO book_copies (book_id,inventory_number,acquisition_date,condition)
SELECT b.book_id,'INV-' || right(b.isbn,4) || '-' || n,CURRENT_DATE-180,
CASE WHEN b.isbn='9780000000012' AND n=2 THEN 'lost'
     WHEN b.isbn='9780000000011' AND n=2 THEN 'damaged' ELSE 'good' END
FROM books b CROSS JOIN generate_series(1,2) AS g(n);

-- 7. Loans: use a 14-day borrowing period. NULL return date means active.
-- Includes four active loans (two overdue) and eight historical loans.
INSERT INTO loans (copy_id,member_id,loan_date,due_date,return_date)
SELECT c.copy_id,m.member_id,CURRENT_DATE-v.days_ago,CURRENT_DATE-v.days_ago+14,
CASE WHEN v.return_ago IS NULL THEN NULL ELSE CURRENT_DATE-v.return_ago END
FROM (VALUES
('INV-0001-1','aida@example.com',5,NULL::integer),
('INV-0002-1','timur@example.com',8,NULL),
('INV-0003-1','alina@example.com',20,NULL),
('INV-0004-1','amir@example.com',25,NULL),
('INV-0001-1','dana@example.com',60,50),
('INV-0005-1','aida@example.com',50,40),
('INV-0006-1','timur@example.com',45,32),
('INV-0007-1','nika@example.com',40,30),
('INV-0008-1','adam@example.com',40,20),
('INV-0009-1','sofia@example.com',35,18),
('INV-0010-1','lara@example.com',30,10),
('INV-0011-1','dana@example.com',28,7)
) AS v(inventory,email,days_ago,return_ago)
JOIN book_copies c ON c.inventory_number=v.inventory
JOIN members m ON m.email=v.email;

-- 8. Fines: calculate 10 KGS per overdue day for returned books.
-- Two fines are paid and two unpaid. Active overdue loans are not yet assessed.
INSERT INTO fines (loan_id,amount,created_at,paid_at)
SELECT l.loan_id,(l.return_date-l.due_date)*10,
       l.return_date::timestamp,
       CASE WHEN c.inventory_number IN ('INV-0008-1','INV-0009-1')
            THEN l.return_date::timestamp + interval '1 day' ELSE NULL END
FROM loans l JOIN book_copies c ON c.copy_id=l.copy_id
WHERE l.return_date > l.due_date;
COMMIT;

-- 9. Verification: expected counts are 10, 5, 12, 13, 24, 10, 12, 4.
SELECT 'authors' AS table_name,COUNT(*) AS records FROM authors
UNION ALL SELECT 'categories',COUNT(*) FROM categories
UNION ALL SELECT 'books',COUNT(*) FROM books
UNION ALL SELECT 'book_authors',COUNT(*) FROM book_authors
UNION ALL SELECT 'book_copies',COUNT(*) FROM book_copies
UNION ALL SELECT 'members',COUNT(*) FROM members
UNION ALL SELECT 'loans',COUNT(*) FROM loans
UNION ALL SELECT 'fines',COUNT(*) FROM fines;

-- Expected: 4 active loans, 2 overdue loans, 8 returned loans at insertion time.
SELECT COUNT(*) FILTER (WHERE return_date IS NULL) AS active_loans,
       COUNT(*) FILTER (WHERE return_date IS NULL AND due_date<CURRENT_DATE) AS overdue_loans,
       COUNT(*) FILTER (WHERE return_date IS NOT NULL) AS returned_loans
FROM loans;

-- Expected: 2 paid and 2 unpaid fines; total assessed amount 220 KGS.
SELECT COUNT(*) FILTER (WHERE paid_at IS NOT NULL) AS paid_fines,
       COUNT(*) FILTER (WHERE paid_at IS NULL) AS unpaid_fines,
       SUM(amount) AS total_fines FROM fines;
