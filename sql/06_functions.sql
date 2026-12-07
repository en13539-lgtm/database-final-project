-- Library Management System: business logic (PostgreSQL).
\pset pager off
BEGIN;

-- Calculate the penalty for a loan as of a supplied date (or its return date).
-- The default rate is 10 KGS per overdue day.
CREATE OR REPLACE FUNCTION library.calculate_fine(p_loan_id integer, p_as_of date DEFAULT CURRENT_DATE)
RETURNS numeric LANGUAGE plpgsql STABLE AS $$
DECLARE v_due date; v_return date;
BEGIN
    SELECT due_date, return_date INTO v_due, v_return
    FROM library.loans WHERE loan_id = p_loan_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'Loan % does not exist', p_loan_id; END IF;
    IF p_as_of IS NULL THEN RAISE EXCEPTION 'Date is required'; END IF;
    RETURN GREATEST(0, COALESCE(v_return, p_as_of) - v_due) * 10.00;
END;
$$;

-- Issue a copy for 14 days. Lock the member first to serialize borrowing
-- requests for that member, then lock the copy to serialize its allocation.
-- Intended for PostgreSQL's default READ COMMITTED isolation level.
CREATE OR REPLACE FUNCTION library.borrow_book(p_member_id integer, p_copy_id integer)
RETURNS integer LANGUAGE plpgsql AS $$
DECLARE v_active boolean; v_condition varchar; v_count bigint; v_id integer;
BEGIN
    SELECT is_active INTO v_active FROM library.members
    WHERE member_id = p_member_id FOR UPDATE;
    IF NOT FOUND OR NOT v_active THEN RAISE EXCEPTION 'Member is missing or inactive'; END IF;
    SELECT COUNT(*) INTO v_count FROM library.loans
    WHERE member_id = p_member_id AND return_date IS NULL;
    IF v_count >= 5 THEN RAISE EXCEPTION 'Maximum five active loans allowed'; END IF;
    SELECT condition INTO v_condition FROM library.book_copies
    WHERE copy_id = p_copy_id FOR UPDATE;
    IF NOT FOUND OR v_condition <> 'good' THEN RAISE EXCEPTION 'Copy is missing or not in good condition'; END IF;
    IF EXISTS (SELECT 1 FROM library.loans WHERE copy_id = p_copy_id AND return_date IS NULL) THEN
        RAISE EXCEPTION 'Copy is already borrowed';
    END IF;
    INSERT INTO library.loans(copy_id, member_id, loan_date, due_date)
    VALUES (p_copy_id, p_member_id, CURRENT_DATE, CURRENT_DATE + 14)
    RETURNING loan_id INTO v_id;
    RETURN v_id;
END;
$$;

-- Return a loan and create its fine, if any, in the same transaction.
-- Lock the loan to prevent duplicate returns. Return the penalty amount.
CREATE OR REPLACE FUNCTION library.return_book(p_loan_id integer)
RETURNS numeric LANGUAGE plpgsql AS $$
DECLARE v_return date; v_amount numeric;
BEGIN
    SELECT return_date INTO v_return FROM library.loans
    WHERE loan_id = p_loan_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Loan does not exist'; END IF;
    IF v_return IS NOT NULL THEN RAISE EXCEPTION 'Loan already returned'; END IF;
    UPDATE library.loans SET return_date = CURRENT_DATE WHERE loan_id = p_loan_id;
    v_amount := library.calculate_fine(p_loan_id);
    IF v_amount > 0 THEN
        INSERT INTO library.fines(loan_id, amount) VALUES (p_loan_id, v_amount);
    END IF;
    RETURN v_amount;
END;
$$;

-- Mark an unpaid fine as paid; reject missing or already paid fines.
CREATE OR REPLACE FUNCTION library.pay_fine(p_fine_id integer)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
    UPDATE library.fines SET paid_at = CURRENT_TIMESTAMP
    WHERE fine_id = p_fine_id AND paid_at IS NULL;
    IF NOT FOUND THEN RAISE EXCEPTION 'Fine is missing or already paid'; END IF;
END;
$$;

-- Return good copies with no active loan. NULL book ID means all books.
CREATE OR REPLACE FUNCTION library.get_available_copies(p_book_id integer DEFAULT NULL)
RETURNS TABLE(copy_id integer, book_id integer, title varchar, inventory_number varchar)
LANGUAGE sql STABLE AS $$
    SELECT c.copy_id, c.book_id, b.title, c.inventory_number
    FROM library.book_copies c JOIN library.books b ON b.book_id = c.book_id
    WHERE c.condition = 'good' AND (p_book_id IS NULL OR c.book_id = p_book_id)
      AND NOT EXISTS (SELECT 1 FROM library.loans l WHERE l.copy_id = c.copy_id AND l.return_date IS NULL)
    ORDER BY c.copy_id;
$$;
COMMIT;

-- Verify installed functions and inspect available copies.
\df library.*
SELECT * FROM library.get_available_copies();
SELECT loan_id, library.calculate_fine(loan_id) AS calculated_fine
FROM library.loans WHERE return_date IS NULL AND due_date < CURRENT_DATE;

-- Demonstrate borrowing, returning and paying a fine without changing sample rows.
BEGIN;
DO $$
DECLARE v_member integer; v_copy integer; v_loan integer; v_fine integer; v_amount numeric;
BEGIN
    SELECT m.member_id INTO STRICT v_member FROM library.members m
    WHERE m.is_active AND (SELECT COUNT(*) FROM library.loans l WHERE l.member_id=m.member_id AND l.return_date IS NULL) < 5
    ORDER BY m.member_id LIMIT 1;
    SELECT a.copy_id INTO STRICT v_copy FROM library.get_available_copies() a LIMIT 1;
    v_loan := library.borrow_book(v_member, v_copy);
    RAISE NOTICE 'Borrowed copy %, loan %', v_copy, v_loan;
    -- Simulate a loan that became overdue seven days ago.
    UPDATE library.loans SET loan_date=CURRENT_DATE-21, due_date=CURRENT_DATE-7 WHERE loan_id=v_loan;
    v_amount := library.return_book(v_loan);
    IF v_amount <> 70 THEN RAISE EXCEPTION 'Expected fine of 70 KGS'; END IF;
    SELECT fine_id INTO STRICT v_fine FROM library.fines WHERE loan_id=v_loan;
    PERFORM library.pay_fine(v_fine);
    IF NOT EXISTS (SELECT 1 FROM library.fines WHERE fine_id=v_fine AND paid_at IS NOT NULL) THEN
        RAISE EXCEPTION 'Payment verification failed';
    END IF;
    RAISE NOTICE 'Returned book; fine % KGS; payment verified', v_amount;
END;
$$;
ROLLBACK;
-- Demo rows are rolled back; identity sequences may still advance.
-- Direct table writes can bypass function-level rules. Restrict them in the security stage.
