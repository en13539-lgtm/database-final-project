# SQL Injection Demonstration

Run only against the local educational library database. Requires the `library.book_catalog` view with `title` and `isbn` columns and the `library_reader` role from stage 12. The connecting account must be authorized to SET ROLE library_reader. Both scripts use read-only transactions and restricted permissions.

## Setup

From the repository root:

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r security/requirements.txt
export DATABASE_URL='dbname=library_management'
```

## Demonstration

Run `python security/vulnerable.py` and enter an existing title, then repeat with the educational test input `' OR '1'='1`. The latter changes the WHERE predicate to a tautology and returns the catalog rather than one title.

Run `python security/secure.py` with the same two inputs. The second input is treated as a literal title and should return zero rows. Use an existing title from the catalog for the normal search.

## Prevention

Use parameterized queries, least-privilege roles, read-only transactions where appropriate, and input validation as an additional control. Never use the vulnerable script in production. Do not commit credentials or `.venv/`.

## Presentation

Show the normal search, the unexpected catalog results from the vulnerable search, and zero matches from the secure search. Explain that parameters separate SQL syntax from data.
