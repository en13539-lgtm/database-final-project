"""Safe book search using bound SQL parameters."""
import os
import psycopg

title = input('Book title: ')
# The placeholder is not quoted. The driver binds the value separately.
query = 'SELECT title, isbn FROM library.book_catalog WHERE title = %s'
with psycopg.connect(os.getenv('DATABASE_URL', 'dbname=library_management')) as conn:
    with conn.cursor() as cur:
        cur.execute('SET TRANSACTION READ ONLY')
        cur.execute('SET LOCAL ROLE library_reader')
        cur.execute(query, (title,))
        rows = cur.fetchall()
        for row in rows:
            print(row)
        print('Matching rows:', len(rows))
