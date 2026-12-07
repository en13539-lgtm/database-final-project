-- Library Management System — Database Implementation
-- Should run once against the initialized library_management database:
-- psql -d library_management -v ON_ERROR_STOP=1 -f 02_create_tables.sql

-- Select the schema for this session and verify the connection.
SET search_path TO library, public;
SELECT current_database(), current_schema();

-- Execute schema creation atomically: either all objects are created or none are.
BEGIN;

-- 1. Authors: stores author information. Identity generates unique primary keys.
CREATE TABLE authors (
    author_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    birth_date DATE,
    nationality VARCHAR(100)
);

-- 2. Categories: stores book categories. UNIQUE prevents duplicate names.
CREATE TABLE categories (
    category_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    description TEXT
);

-- 3. Members: stores registered readers. Defaults set registration date and active status.
CREATE TABLE members (
    member_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    phone VARCHAR(30),
    registration_date DATE NOT NULL DEFAULT CURRENT_DATE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE
);

-- 4. Books: stores bibliographic information, not individual physical copies.
-- The foreign key requires an existing category. CHECK validates year and ISBN-13 format.
-- The ISBN check validates digit count, not the checksum.
CREATE TABLE books (
    book_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    isbn VARCHAR(13) NOT NULL UNIQUE,
    category_id INTEGER NOT NULL,
    publication_year SMALLINT,
    publisher VARCHAR(150),
    description TEXT,
    CONSTRAINT fk_books_category FOREIGN KEY (category_id) REFERENCES categories(category_id),
    CONSTRAINT chk_publication_year CHECK (publication_year > 0),
    CONSTRAINT chk_isbn CHECK (isbn ~ '^[0-9]{13}$')
);

-- 5. Book authors: implements the many-to-many relationship.
-- Composite primary key prevents duplicate book-author pairs.
-- CASCADE removes junction records when a referenced book or author is deleted.
CREATE TABLE book_authors (
    book_id INTEGER NOT NULL,
    author_id INTEGER NOT NULL,
    PRIMARY KEY (book_id, author_id),
    CONSTRAINT fk_book_authors_book FOREIGN KEY (book_id) REFERENCES books(book_id) ON DELETE CASCADE,
    CONSTRAINT fk_book_authors_author FOREIGN KEY (author_id) REFERENCES authors(author_id) ON DELETE CASCADE
);

-- 6. Book copies: tracks physical copies using unique inventory numbers.
-- CHECK restricts condition to supported values; availability is derived from loans and condition.
CREATE TABLE book_copies (
    copy_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    book_id INTEGER NOT NULL,
    inventory_number VARCHAR(50) NOT NULL UNIQUE,
    acquisition_date DATE NOT NULL DEFAULT CURRENT_DATE,
    condition VARCHAR(20) NOT NULL DEFAULT 'good',
    CONSTRAINT fk_book_copies_book FOREIGN KEY (book_id) REFERENCES books(book_id),
    CONSTRAINT chk_copy_condition CHECK (condition IN ('good', 'damaged', 'lost'))
);

-- 7. Loans: records borrowing history for individual copies and members.
-- NULL return_date means the loan is active. CHECK prevents invalid date ordering.
CREATE TABLE loans (
    loan_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    copy_id INTEGER NOT NULL,
    member_id INTEGER NOT NULL,
    loan_date DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date DATE NOT NULL,
    return_date DATE,
    CONSTRAINT fk_loans_copy FOREIGN KEY (copy_id) REFERENCES book_copies(copy_id),
    CONSTRAINT fk_loans_member FOREIGN KEY (member_id) REFERENCES members(member_id),
    CONSTRAINT chk_due_date CHECK (due_date >= loan_date),
    CONSTRAINT chk_return_date CHECK (return_date >= loan_date)
);

-- 8. Fines: records positive monetary penalties and payment dates.
-- UNIQUE loan_id allows at most one fine per loan. NUMERIC stores exact decimal amounts.
CREATE TABLE fines (
    fine_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    loan_id INTEGER NOT NULL UNIQUE,
    amount NUMERIC(10,2) NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    paid_at TIMESTAMP,
    CONSTRAINT fk_fines_loan FOREIGN KEY (loan_id) REFERENCES loans(loan_id),
    CONSTRAINT chk_fine_amount CHECK (amount > 0),
    CONSTRAINT chk_payment_date CHECK (paid_at >= created_at)
);

-- Partial unique index: prevents simultaneous active loans for the same copy,
-- while allowing multiple historical loans after a copy is returned.
CREATE UNIQUE INDEX uq_active_loan_per_copy
ON loans(copy_id)
WHERE return_date IS NULL;

-- Persist all schema changes.
COMMIT;

-- Verification: list all tables (expected: eight).
\dt library.*

-- Display columns, constraints and indexes for selected tables.
\d library.books
\d library.loans

-- List indexes in the library schema.
\di library.*

-- Inspect table constraints through the information schema.
SELECT table_name, constraint_name, constraint_type
FROM information_schema.table_constraints
WHERE table_schema = 'library'
ORDER BY table_name, constraint_type;

-- Count base tables
SELECT COUNT(*) AS total_tables
FROM information_schema.tables
WHERE table_schema = 'library'
  AND table_type = 'BASE TABLE';
