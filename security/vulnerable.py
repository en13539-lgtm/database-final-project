"""Educational demonstration: run only against the local sample database."""
import os
import psycopg

# User input is incorrectly inserted directly into SQL syntax.
title = input('Book title: ')
query = f"SELECT title, isbn FROM library.book_catalog WHERE title = '{title}'"
print('SQL:', query)
with psycopg.connect(os.getenv('DATABASE_URL', 'dbname=library_management')) as conn:
    with conn.cursor() as cur:
        # Restrict the demonstration to read-only operations and reader permissions.
        cur.execute('SET TRANSACTION READ ONLY')
        cur.execute('SET LOCAL ROLE library_reader')
        cur.execute(query)
        rows = cur.fetchall()
        for row in rows:
            print(row)
        print('Matching rows:', len(rows))
