# Database Design

The Library Management System uses PostgreSQL, database `library_management`, and schema `library`. This document describes the planned schema, not a verified implementation.

## Entities and attributes

### `authors`

  Column          Definition
  --------------- -----------------------
  `author_id`     INTEGER PK IDENTITY
  `first_name`    VARCHAR(100) NOT NULL
  `last_name`     VARCHAR(100) NOT NULL
  `birth_date`    DATE
  `nationality`   VARCHAR(100)

### `categories`

  Column          Definition
  --------------- ------------------------------
  `category_id`   INTEGER PK IDENTITY
  `name`          VARCHAR(100) NOT NULL UNIQUE
  `description`   TEXT

### `books`

  Column               Definition
  -------------------- -----------------------------
  `book_id`            INTEGER PK IDENTITY
  `title`              VARCHAR(255) NOT NULL
  `isbn`               VARCHAR(13) NOT NULL UNIQUE
  `category_id`        INTEGER FK NOT NULL
  `publication_year`   SMALLINT CHECK
  `publisher`          VARCHAR(150)
  `description`        TEXT

### `book_authors`

  Column        Definition
  ------------- ---------------
  `book_id`     INTEGER PK FK
  `author_id`   INTEGER PK FK

### `book_copies`

  Column               Definition
  -------------------- -----------------------------
  `copy_id`            INTEGER PK IDENTITY
  `book_id`            INTEGER FK NOT NULL
  `inventory_number`   VARCHAR(50) NOT NULL UNIQUE
  `acquisition_date`   DATE DEFAULT CURRENT_DATE
  `condition`          VARCHAR(20) NOT NULL CHECK

### `members`

  Column                Definition
  --------------------- -------------------------------
  `member_id`           INTEGER PK IDENTITY
  `first_name`          VARCHAR(100) NOT NULL
  `last_name`           VARCHAR(100) NOT NULL
  `email`               VARCHAR(255) NOT NULL UNIQUE
  `phone`               VARCHAR(30)
  `registration_date`   DATE DEFAULT CURRENT_DATE
  `is_active`           BOOLEAN NOT NULL DEFAULT TRUE

### `loans`

  Column          Definition
  --------------- ------------------------------------
  `loan_id`       INTEGER PK IDENTITY
  `copy_id`       INTEGER FK NOT NULL
  `member_id`     INTEGER FK NOT NULL
  `loan_date`     DATE NOT NULL DEFAULT CURRENT_DATE
  `due_date`      DATE NOT NULL
  `return_date`   DATE CHECK

### `fines`

  Column         Definition
  -------------- -------------------------------------
  `fine_id`      INTEGER PK IDENTITY
  `loan_id`      INTEGER FK NOT NULL UNIQUE
  `amount`       NUMERIC(10,2) NOT NULL CHECK
  `created_at`   TIMESTAMP DEFAULT CURRENT_TIMESTAMP
  `paid_at`      TIMESTAMP

## Relationships

  Parent        Child          Foreign key   Cardinality
  ------------- -------------- ------------- -------------
  categories    books          category_id   1 to 0..N
  books         book_authors   book_id       1 to 0..N
  authors       book_authors   author_id     1 to 0..N
  books         book_copies    book_id       1 to 0..N
  book_copies   loans          copy_id       1 to 0..N
  members       loans          member_id     1 to 0..N
  loans         fines          loan_id       1 to 0..1

## Business rules

-   Books have unique ISBNs; copies have unique inventory numbers.
-   The book_authors composite primary key prevents duplicate author associations.
-   Copy condition is good, damaged, or lost. Only good copies without an active loan are available.
-   Only active members may borrow, with a maximum of five active loans.
-   A copy may have at most one active loan (enforce using a partial unique index on copy_id where return_date IS NULL).
-   Standard loan duration is 14 days; due_date must not precede loan_date, and return_date must not precede loan_date.
-   Overdue fines are 10 KGS per day; amounts must be positive. Each loan has at most one fine.
-   Preserve borrowing history; restrict deletion of referenced records.
-   Loan eligibility and limits require transactional business logic; they are not enforced by the schema alone.

## Creation order

1.  authors, categories, members
2.  books
3.  book_authors, book_copies
4.  loans
5.  fines
