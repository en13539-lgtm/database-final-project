\set ON_ERROR_STOP on
\pset pager off
BEGIN;
SET LOCAL search_path TO library, pg_catalog;
DO $$
DECLARE m integer; c integer; l integer; f integer; ids integer[]; i integer; a numeric; b integer; tag text := txid_current()::text;
BEGIN
 SELECT book_id INTO STRICT b FROM books ORDER BY book_id LIMIT 1;
 INSERT INTO members(first_name,last_name,email) VALUES ('Test','Member','test-'||tag||'@example.invalid') RETURNING member_id INTO m;
 FOR i IN 1..6 LOOP
  INSERT INTO book_copies(book_id,inventory_number) VALUES(b,'TEST-'||tag||'-'||i) RETURNING copy_id INTO c;
  ids := array_append(ids,c);
 END LOOP;
 l := library.borrow_book(m,ids[1]);
 IF NOT EXISTS(SELECT FROM loans WHERE loan_id=l AND due_date=CURRENT_DATE+14 AND return_date IS NULL) THEN RAISE EXCEPTION 'T01 failed'; END IF;
 RAISE NOTICE 'PASS T01';
 BEGIN PERFORM library.borrow_book(m,ids[1]); RAISE EXCEPTION 'T02 failed' USING ERRCODE='XX000'; EXCEPTION WHEN raise_exception THEN IF SQLERRM <> 'Copy is already borrowed' THEN RAISE; END IF; END;
 RAISE NOTICE 'PASS T02';
 UPDATE members SET is_active=false WHERE member_id=m;
 BEGIN PERFORM library.borrow_book(m,ids[2]); RAISE EXCEPTION 'T03 failed' USING ERRCODE='XX000'; EXCEPTION WHEN raise_exception THEN IF SQLERRM <> 'Member is missing or inactive' THEN RAISE; END IF; END;
 UPDATE members SET is_active=true WHERE member_id=m;
 RAISE NOTICE 'PASS T03';
 FOR i IN 2..5 LOOP PERFORM library.borrow_book(m,ids[i]); END LOOP;
 BEGIN PERFORM library.borrow_book(m,ids[6]); RAISE EXCEPTION 'T04 failed' USING ERRCODE='XX000'; EXCEPTION WHEN raise_exception THEN IF SQLERRM <> 'Maximum five active loans allowed' THEN RAISE; END IF; END;
 RAISE NOTICE 'PASS T04';
 a := library.return_book(l);
 IF a IS DISTINCT FROM 0 OR EXISTS(SELECT FROM fines WHERE loan_id=l) THEN RAISE EXCEPTION 'T06 failed'; END IF;
 RAISE NOTICE 'PASS T06';
 UPDATE book_copies SET condition='damaged' WHERE copy_id=ids[6];
 BEGIN PERFORM library.borrow_book(m,ids[6]); RAISE EXCEPTION 'T05 failed' USING ERRCODE='XX000'; EXCEPTION WHEN raise_exception THEN IF SQLERRM <> 'Copy is missing or not in good condition' THEN RAISE; END IF; END;
 RAISE NOTICE 'PASS T05';
 SELECT loan_id INTO STRICT l FROM loans WHERE copy_id=ids[2] AND return_date IS NULL;
 UPDATE loans SET loan_date=CURRENT_DATE-21,due_date=CURRENT_DATE-7 WHERE loan_id=l;
 a := library.return_book(l);
 SELECT fine_id INTO STRICT f FROM fines WHERE loan_id=l AND amount=70;
 IF a IS DISTINCT FROM 70 THEN RAISE EXCEPTION 'T07 failed'; END IF;
 RAISE NOTICE 'PASS T07';
 BEGIN PERFORM library.return_book(l); RAISE EXCEPTION 'T08 failed' USING ERRCODE='XX000'; EXCEPTION WHEN raise_exception THEN IF SQLERRM <> 'Loan already returned' THEN RAISE; END IF; END;
 RAISE NOTICE 'PASS T08';
 PERFORM library.pay_fine(f);
 IF NOT EXISTS(SELECT FROM fines WHERE fine_id=f AND paid_at IS NOT NULL) THEN RAISE EXCEPTION 'T09 failed'; END IF;
 RAISE NOTICE 'PASS T09';
 BEGIN PERFORM library.pay_fine(f); RAISE EXCEPTION 'T10 failed' USING ERRCODE='XX000'; EXCEPTION WHEN raise_exception THEN IF SQLERRM <> 'Fine is missing or already paid' THEN RAISE; END IF; END;
 RAISE NOTICE 'PASS T10';
 BEGIN INSERT INTO members(first_name,last_name,email) SELECT first_name,last_name,email FROM members WHERE member_id=m; RAISE EXCEPTION 'Unique test failed' USING ERRCODE='XX000'; EXCEPTION WHEN unique_violation THEN NULL; END;
 BEGIN UPDATE book_copies SET condition='invalid' WHERE copy_id=ids[6]; RAISE EXCEPTION 'Check test failed' USING ERRCODE='XX000'; EXCEPTION WHEN check_violation THEN NULL; END;
 BEGIN INSERT INTO book_copies(book_id,inventory_number) VALUES(NULL,'NULL-TEST-'||tag); RAISE EXCEPTION 'Not null test failed' USING ERRCODE='XX000'; EXCEPTION WHEN not_null_violation THEN NULL; END;
 BEGIN INSERT INTO book_copies(book_id,inventory_number) VALUES(-1,'FK-TEST-'||tag); RAISE EXCEPTION 'FK test failed' USING ERRCODE='XX000'; EXCEPTION WHEN foreign_key_violation THEN NULL; END;
 IF has_table_privilege('library_reader','library.members','SELECT') OR has_table_privilege('librarian','library.loans','INSERT') OR NOT has_table_privilege('library_reader','library.book_catalog','SELECT') THEN RAISE EXCEPTION 'RBAC test failed'; END IF;
 RAISE NOTICE 'PASS constraints and RBAC';
END $$;
ROLLBACK;
\echo PASS: automated tests completed; test rows rolled back.
