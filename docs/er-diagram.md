# Entity-Relationship Diagram

The diagram represents the planned relational schema.

``` mermaid
erDiagram
    CATEGORIES ||--o{ BOOKS : "category_id"
    BOOKS ||--o{ BOOK_AUTHORS : "book_id"
    AUTHORS ||--o{ BOOK_AUTHORS : "author_id"
    BOOKS ||--o{ BOOK_COPIES : "book_id"
    BOOK_COPIES ||--o{ LOANS : "copy_id"
    MEMBERS ||--o{ LOANS : "member_id"
    LOANS ||--o| FINES : "loan_id"
    AUTHORS {
        integer author_id PK
        varchar first_name
        varchar last_name
        date birth_date
        varchar nationality
    }
    CATEGORIES {
        integer category_id PK
        varchar name
        text description
    }
    BOOKS {
        integer book_id PK
        varchar title
        varchar isbn
        integer category_id FK
        smallint publication_year
        varchar publisher
        text description
    }
    BOOK_AUTHORS {
        integer book_id PK, FK
        integer author_id PK, FK
    }
    BOOK_COPIES {
        integer copy_id PK
        integer book_id FK
        varchar inventory_number
        date acquisition_date
        varchar condition
    }
    MEMBERS {
        integer member_id PK
        varchar first_name
        varchar last_name
        varchar email
        varchar phone
        date registration_date
        boolean is_active
    }
    LOANS {
        integer loan_id PK
        integer copy_id FK
        integer member_id FK
        date loan_date
        date due_date
        date return_date
    }
    FINES {
        integer fine_id PK
        integer loan_id FK
        numeric amount
        timestamp created_at
        timestamp paid_at
    }
```

Each child references exactly one parent. A parent may have zero or many children, except loans, which may have zero or one fine. Books and authors have a many-to-many relationship through book_authors. The composite primary key is (book_id, author_id). Availability is derived from copy condition and active loans.
