# Database Normalization

## First Normal Form (1NF)

Each attribute contains a single value and repeating groups are eliminated. Rather than storing a comma-separated list of authors in books, each book-author association is stored as a separate row in book_authors.

## Second Normal Form (2NF)

Every non-key attribute must depend on the entire candidate key. The junction table book_authors has a composite key (book_id, author_id) and no non-key attributes. Author names and book titles are stored in their respective tables, avoiding partial dependencies.

## Third Normal Form (3NF)

Non-key attributes must not depend transitively on a candidate key through another non-key attribute. For example, books stores category_id rather than category_name; category details belong in categories. Loans store member_id and copy_id rather than duplicating member names or book titles.

## Functional dependencies

  --------------------------------------------------------------------------------------------------------------------
  Relation                Determinant             Dependent attributes
  ----------------------- ----------------------- --------------------------------------------------------------------
  authors                 author_id               first_name, last_name, birth_date, nationality

  categories              category_id             name, description

  books                   book_id                 title, isbn, category_id, publication_year, publisher, description

  book_authors            book_id, author_id      None

  book_copies             copy_id                 book_id, inventory_number, acquisition_date, condition

  members                 member_id               first_name, last_name, email, phone, registration_date, is_active

  loans                   loan_id                 copy_id, member_id, loan_date, due_date, return_date

  fines                   fine_id                 loan_id, amount, created_at, paid_at
  --------------------------------------------------------------------------------------------------------------------

Alternate candidate keys include categories.name, books.isbn, book_copies.inventory_number, members.email and fines.loan_id. Under the assumed functional dependencies, the proposed schema satisfies 3NF. Fine amounts represent assessed charges; availability is derived rather than duplicated. The publisher is treated as a simple text attribute because no independent publisher details are required.
