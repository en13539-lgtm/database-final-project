-- Library Management System: transactions and ACID demonstrations.

\pset pager off
\set ON_ERROR_STOP on

-- 1. COMMIT: persist a new category, then verify it in a new transaction.
BEGIN;
INSERT INTO library.categories(name) VALUES ('Transaction Demo') RETURNING category_id AS demo_category_id \gset
COMMIT;
SELECT * FROM library.categories WHERE category_id = :demo_category_id;
-- Remove the committed demonstration record.
BEGIN;
DELETE FROM library.categories WHERE category_id = :demo_category_id;
COMMIT;

-- 2. ROLLBACK: borrow a book, then cancel the entire operation.
BEGIN;
SELECT member_id AS demo_member FROM library.members m WHERE is_active
AND (SELECT count(*) FROM library.loans l WHERE l.member_id=m.member_id AND return_date IS NULL)<5 ORDER BY member_id LIMIT 1 \gset
SELECT copy_id AS demo_copy FROM library.get_available_copies() LIMIT 1 \gset
SELECT library.borrow_book(:demo_member, :demo_copy) AS demo_loan \gset
SELECT * FROM library.loans WHERE loan_id = :demo_loan;
ROLLBACK;
SELECT NOT EXISTS (SELECT 1 FROM library.loans WHERE loan_id = :demo_loan) AS rollback_verified;

-- 3. SAVEPOINT: keep the loan but undo a simulated return and fine.
BEGIN;
SELECT library.borrow_book(:demo_member, :demo_copy) AS demo_loan \gset
UPDATE library.loans SET loan_date=CURRENT_DATE-21, due_date=CURRENT_DATE-7 WHERE loan_id=:demo_loan;
SAVEPOINT before_return;
SELECT library.return_book(:demo_loan) AS expected_fine_70;
SELECT * FROM library.fines WHERE loan_id=:demo_loan;
ROLLBACK TO SAVEPOINT before_return;
SELECT return_date IS NULL AS loan_still_active,
       NOT EXISTS (SELECT 1 FROM library.fines f WHERE f.loan_id=l.loan_id) AS fine_undone
FROM library.loans l WHERE loan_id=:demo_loan;
RELEASE SAVEPOINT before_return;
ROLLBACK;

-- 4. Consistency: catch an expected unique constraint violation.
-- PL/pgSQL exception blocks roll back the failed subtransaction.
BEGIN;
DO $$
DECLARE v_member integer; v_copy integer;
BEGIN
 SELECT member_id INTO STRICT v_member FROM library.members WHERE is_active ORDER BY member_id LIMIT 1;
 SELECT copy_id INTO STRICT v_copy FROM library.get_available_copies() LIMIT 1;
 INSERT INTO library.loans(copy_id,member_id,due_date) VALUES(v_copy,v_member,CURRENT_DATE+14);
 BEGIN
   INSERT INTO library.loans(copy_id,member_id,due_date) VALUES(v_copy,v_member,CURRENT_DATE+14);
   RAISE EXCEPTION 'Expected unique violation did not occur';
 EXCEPTION WHEN unique_violation THEN
   RAISE NOTICE 'Consistency verified: duplicate active loan rejected';
 END;
END $$;
ROLLBACK;

-- 5. Inspect transaction isolation levels.
SHOW default_transaction_isolation;
BEGIN ISOLATION LEVEL READ COMMITTED;
SHOW transaction_isolation;
ROLLBACK;
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SHOW transaction_isolation;
ROLLBACK;
BEGIN ISOLATION LEVEL SERIALIZABLE READ ONLY;
SHOW transaction_isolation;
ROLLBACK;

-- 6. Manual concurrency demonstration (two separate psql sessions).
-- Select two different eligible active members and the same available copy.
-- Session A: BEGIN; SELECT library.borrow_book(member_a, copy_id);
-- Session B: BEGIN; SELECT library.borrow_book(member_b, copy_id);
-- B waits for A's row lock. In A execute ROLLBACK; B can then succeed.
-- In B execute ROLLBACK to preserve sample data.
-- Alternatively commit A: B should reject the already borrowed copy.
-- That alternative changes sample data and requires a dedicated test database.
-- Durability: verify a committed record after a reconnect or controlled restart
-- in a test database; this script does not restart the server.

-- 7. Final verification: original sample counts should remain unchanged.
SELECT count(*) AS total_loans FROM library.loans;
SELECT count(*) AS total_fines, sum(amount) AS total_fine_amount FROM library.fines;
SELECT count(*) AS total_categories FROM library.categories;
