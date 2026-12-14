# Library API

A JSON API for a small library: its catalogue of books, its readers, loans of books to readers, and email reminders of due dates.

**Contents:**
- [About](#about)
- [Running locally](#running-locally), and [running the tests](#running-the-tests)
- [API](#api)
- [Decisions](#decisions)
- [Limitations and ideas](#limitations-and-ideas)

## About

- **Books** have a unique 6-digit serial number, a title and an author. The API adds, lists, shows and deletes them.
  - The list shows whether each book is available or borrowed, and by whom.
  - A single book comes with its full borrowing history.
- **Readers** have a unique 6-digit library card number, a name and a unique email. They come from the seeds.
- **Loans**: a reader borrows a book by card number and returns it later. A loan lasts 30 days.
- **Reminders**: readers get an email 3 days before the due date and on the due date.
- **No authentication**: every endpoint is open.

**Stack:**
- Ruby 4.0.10 and Rails 8.1 in API-only mode;
- PostgreSQL 18;
- Solid Queue for background jobs and their daily schedule;
- HAML for the mail templates;
- RSpec and FactoryBot for the tests.

**Docker Compose services:**

| service | what it runs |
|---|---|
| `db` | PostgreSQL 18 |
| `web` | the API (Puma) on port 3000 |
| `jobs` | Solid Queue (`bin/jobs`): the daily reminders and the delivery of their mails |

The reasons behind these choices are in [Decisions](#decisions).

## Running locally

### Requirements

- **Docker** with Docker Compose v2 (the `docker compose` command). Tested with Docker 20.10 and Compose 2.10.
- **Free ports** 3000 (the API) and 5433 (PostgreSQL, on localhost only). Both can be changed, see [Changing the ports](#changing-the-ports).
- **curl**, for the examples.

The tests need nothing more when they run in Docker, see [Running the tests](#running-the-tests).

### Starting the app

1. Clone the repository:

   ```sh
   git clone https://github.com/jpolaczek/library_api.git
   ```

2. Go into its directory:

   ```sh
   cd library_api
   ```

3. Build the image and start the services:

   ```sh
   docker compose up --build
   ```

   On the first start:
   - `db` starts PostgreSQL;
   - `web` creates the database, loads its schema and the seeds, and starts the API;
   - `jobs` starts once the API answers.

   Later starts keep the database and only run new migrations.

4. In another terminal, check that the API answers. This returns `200` once it has started:

   ```sh
   curl -i http://localhost:3000/up
   ```

5. List the books from the seeds:

   ```sh
   curl http://localhost:3000/books
   ```

To start the services in the background instead, add `-d`:

```sh
docker compose up --build -d
```

Then follow the logs of the API and the jobs with:

```sh
docker compose logs -f web jobs
```

### Sample data

The seeds create these readers and books.

| card number | reader | email |
|---|---|---|
| `000001` | Anna Kowalska | anna.kowalska@example.com |
| `000002` | Jan Nowak | jan.nowak@example.com |
| `000003` | Maria Wiśniewska | maria.wisniewska@example.com |

| serial number | title | author |
|---|---|---|
| `000001` | Solaris | Stanisław Lem |
| `000002` | Lalka | Bolesław Prus |
| `000003` | Ferdydurke | Witold Gombrowicz |
| `000004` | Pan Tadeusz | Adam Mickiewicz |
| `000005` | Quo vadis | Henryk Sienkiewicz |

### Changing the ports

If port 3000 or 5433 is taken, start the services with other ones:

```sh
WEB_PORT=3001 DB_PORT=5434 docker compose up --build
```

Commands run on the host, such as the tests, then need the same database port:

```sh
DB_PORT=5434 bundle exec rspec
```

### Changing the code

The code is copied into the image, not mounted. After a change, rebuild the image and restart:

```sh
docker compose up --build
```

### Stopping

To stop the services and keep the database:

```sh
docker compose down
```

To stop them and delete the database (the next start creates and seeds it again):

```sh
docker compose down -v
```

### Seeing the email reminders

The `jobs` service sends the reminders every day at 8:00 UTC. In development nothing is sent: each mail is printed in full in the output of `jobs`, and written to `tmp/mails/<recipient>` in its container.

**Previews** of both mails, with sample data, are at http://localhost:3000/rails/mailers/loan_mailer.

**To get a real reminder now:**

1. Borrow a book. The loan is due in 30 days:

   ```sh
   curl -X POST http://localhost:3000/books/000002/borrow -H "Content-Type: application/json" -d '{"card_number": "000002"}'
   ```

2. Move its due date to 3 days from now:

   ```sh
   docker compose exec web bin/rails runner 'Book.find_by!(serial_number: "000002").current_loan.update!(due_at: 3.days.from_now)'
   ```

3. Run the daily job now, instead of waiting for 8:00 UTC:

   ```sh
   docker compose exec web bin/rails runner 'SendLoanRemindersJob.perform_later'
   ```

4. A few seconds later, the mail is in the output of `docker compose up`. When the services run in the background, read it with:

   ```sh
   docker compose logs jobs
   ```

   Or read the files the mails are written to:

   ```sh
   docker compose exec jobs sh -c 'cat tmp/mails/*'
   ```

- **Each reminder goes out once per loan:** running the job again sends nothing new.
- **Encoded text:** the mail is shown as sent, so non-ASCII characters appear encoded (quoted-printable, e.g. `Boles=C5=82aw`).

### Running the tests

#### In Docker

Nothing to install. This starts PostgreSQL if it is not running, creates the test database (without seeds) and runs the tests in a one-off container:

```sh
docker compose run --rm -e RAILS_ENV=test web sh -c "bin/rails db:test:prepare && bundle exec rspec"
```

The container runs the code in the image. After changing the code, rebuild the image first:

```sh
docker compose build
```

#### On the host

The tests run on the host against the PostgreSQL container.

**Requirements:**

- **Ruby 4.0.10**, the version in `.ruby-version`. With rbenv, for example:

  ```sh
  rbenv install 4.0.10
  ```

- **Bundler.**
- **libpq**, which the `pg` gem builds against.
  - On macOS, install it:

    ```sh
    brew install libpq
    ```

    It is keg-only, so tell Bundler where it is:

    ```sh
    bundle config set build.pg --with-pg-config="$(brew --prefix libpq)/bin/pg_config"
    ```

  - On Debian or Ubuntu:

    ```sh
    sudo apt-get install libpq-dev
    ```

**Steps:**

1. Start only PostgreSQL, on localhost:5433:

   ```sh
   docker compose up -d db
   ```

2. Install the gems:

   ```sh
   bundle install
   ```

3. Create the test database from `db/schema.rb`, without seeds:

   ```sh
   bin/rails db:test:prepare
   ```

4. Run the tests:

   ```sh
   bundle exec rspec
   ```

### Running the app on the host

This is optional. It needs the same requirements as the [tests on the host](#on-the-host), and it uses only the database from Docker.

1. Start only PostgreSQL:

   ```sh
   docker compose up -d db
   ```

2. If the `web` and `jobs` containers are running, stop them, so that port 3000 is free:

   ```sh
   docker compose stop web jobs
   ```

3. Install the gems:

   ```sh
   bundle install
   ```

4. Create and seed the development database, or migrate it if it exists:

   ```sh
   bin/rails db:prepare
   ```

5. Start the API on http://localhost:3000:

   ```sh
   bin/rails server
   ```

6. In another terminal, start the jobs. `RAILS_LOG_TO_STDOUT` prints their log, mails included, in the terminal:

   ```sh
   RAILS_LOG_TO_STDOUT=1 bin/jobs
   ```

## API

- **Bodies are JSON.** Send them with `Content-Type: application/json`. Every response is JSON.
- **Books are addressed by serial number.** A deleted book is `404` everywhere.
- **Times** are ISO 8601, in UTC.
- **Errors** look like `{"error": "Book not found"}`.
- **Validation errors** list the messages of each attribute: `{"errors": {"title": ["can't be blank"]}}`.
- **A body that is not valid JSON** gets `400 {"error": "Request body is not valid JSON"}`.
- **Lists come in pages**: the list of books, and a book's borrowing history. See [Pagination](#pagination).

| method | path | what it does |
|---|---|---|
| `GET` | `/books` | list the books, with their status |
| `GET` | `/books/:serial_number` | show a book, with its borrowing history |
| `POST` | `/books` | add a book |
| `DELETE` | `/books/:serial_number` | delete a book |
| `POST` | `/books/:serial_number/borrow` | lend a book to a reader |
| `POST` | `/books/:serial_number/return` | take a book back |
| `GET` | `/up` | health check |

### Pagination

The list of books and a book's borrowing history come in pages. Two query parameters choose the page:

| parameter | meaning | default |
|---|---|---|
| `page` | the page number, from 1 | `1` |
| `per_page` | how many items a page has, from 1 to 100 | `25` |

The response describes the page in `pagination`, next to the list:

```json
{ "page": 1, "per_page": 2, "total_count": 5, "total_pages": 3 }
```

- **Past the last page** the list is empty, with `200`.
- **Other values** get `400`:
  - `{"error": "page must be a positive integer"}`;
  - `{"error": "per_page must be an integer from 1 to 100"}`.

### `GET /books`

The books, ordered by serial number, in pages. Each book shows whether it is `available` or `borrowed`. A borrowed book also shows its current loan.

```sh
curl "http://localhost:3000/books?page=1&per_page=2"
```

`200`:

```json
{
  "books": [
    {
      "serial_number": "000001",
      "title": "Solaris",
      "author": "Stanisław Lem",
      "status": "borrowed",
      "current_loan": {
        "borrowed_at": "2026-12-14T20:11:15.267Z",
        "due_at": "2027-01-13T20:11:15.267Z",
        "user": { "card_number": "000001", "name": "Anna Kowalska" }
      }
    },
    {
      "serial_number": "000002",
      "title": "Lalka",
      "author": "Bolesław Prus",
      "status": "available",
      "current_loan": null
    }
  ],
  "pagination": { "page": 1, "per_page": 2, "total_count": 5, "total_pages": 3 }
}
```

Errors:
- `400` for an invalid `page` or `per_page`, see [Pagination](#pagination).

### `GET /books/:serial_number`

A book as in the list, plus `loans`: its borrowing history, latest first, with the reader's data. A loan with `returned_at: null` is the current one.

The history comes in pages. Here, `pagination` describes the pages of `loans`.

```sh
curl http://localhost:3000/books/000001
```

`200`:

```json
{
  "serial_number": "000001",
  "title": "Solaris",
  "author": "Stanisław Lem",
  "status": "available",
  "current_loan": null,
  "loans": [
    {
      "borrowed_at": "2026-12-14T20:11:15.267Z",
      "due_at": "2027-01-13T20:11:15.267Z",
      "returned_at": "2026-12-14T20:11:16.025Z",
      "user": { "card_number": "000001", "name": "Anna Kowalska", "email": "anna.kowalska@example.com" }
    }
  ],
  "pagination": { "page": 1, "per_page": 25, "total_count": 1, "total_pages": 1 }
}
```

To get an older page of the history:

```sh
curl "http://localhost:3000/books/000001?page=2&per_page=10"
```

Errors:
- `404 {"error": "Book not found"}`;
- `400` for an invalid `page` or `per_page`, see [Pagination](#pagination).

### `POST /books`

Adds a book. All three attributes are required. Any other attribute is ignored. The title and the author have up to 255 characters, and spaces around them are removed.

```sh
curl -X POST http://localhost:3000/books -H "Content-Type: application/json" -d '{"serial_number": "000006", "title": "Lód", "author": "Jacek Dukaj"}'
```

`201`, the book as in the list:

```json
{ "serial_number": "000006", "title": "Lód", "author": "Jacek Dukaj", "status": "available", "current_loan": null }
```

Errors:
- `422` with the messages of each invalid attribute, e.g.:

  ```json
  { "errors": { "serial_number": ["must be exactly 6 digits"], "title": ["can't be blank"], "author": ["can't be blank"] } }
  ```

- `422 {"errors": {"serial_number": ["has already been taken"]}}` for the serial number of another book, a deleted one included.

### `DELETE /books/:serial_number`

Deletes a book, softly: it disappears from the API, but its borrowing history stays in the database and its serial number stays taken.

```sh
curl -X DELETE http://localhost:3000/books/000006
```

`204`, no body.

Errors:
- `404 {"error": "Book not found"}`;
- `409 {"error": "Book is borrowed and cannot be deleted"}`.

### `POST /books/:serial_number/borrow`

Lends the book to the reader with the given library card number. The loan is due in 30 days.

```sh
curl -X POST http://localhost:3000/books/000001/borrow -H "Content-Type: application/json" -d '{"card_number": "000001"}'
```

`201`, the loan:

```json
{
  "borrowed_at": "2026-12-14T20:11:15.267Z",
  "due_at": "2027-01-13T20:11:15.267Z",
  "returned_at": null,
  "user": { "card_number": "000001", "name": "Anna Kowalska", "email": "anna.kowalska@example.com" }
}
```

Errors:
- `400 {"error": "card_number is required"}` when it is missing or not a single value;
- `404 {"error": "Book not found"}`;
- `404 {"error": "User not found"}` for an unknown card number;
- `409 {"error": "Book is already borrowed"}`.

### `POST /books/:serial_number/return`

Takes the book back: ends its current loan. It takes no body.

```sh
curl -X POST http://localhost:3000/books/000001/return
```

`200`, the loan with `returned_at` set:

```json
{
  "borrowed_at": "2026-12-14T20:11:15.267Z",
  "due_at": "2027-01-13T20:11:15.267Z",
  "returned_at": "2026-12-14T20:11:16.025Z",
  "user": { "card_number": "000001", "name": "Anna Kowalska", "email": "anna.kowalska@example.com" }
}
```

Errors:
- `404 {"error": "Book not found"}`;
- `409 {"error": "Book is not borrowed"}`.

### `GET /up`

Health check: `200` once the app has booted, `500` otherwise. The `jobs` service waits for it before starting.

```sh
curl -i http://localhost:3000/up
```

## Decisions

### Data

- **Books are addressed by their serial number.** It is the number on the book, so URLs use it; the database id stays internal.
- **Deleting a book is a soft delete.** The book keeps its borrowing history, and its serial number is never given to another book, so old records never point at the wrong one.
- **A borrowed book cannot be deleted.** A reader still has it, so it should not vanish from the API; the answer is `409`.
- **Readers come from the seeds.** The task asks for no operations on readers, so there is no endpoint for them.
- **In the code a reader is a `User`, and a borrowing is a `Loan`.** The `users` table holds a person's personal data: card number, name and email. Being a reader is a role of that person, not what the record is, and a member of staff who uses the API can be a reader too.
- **Whether a book is out comes from its loans**, as a loan without `returned_at`, not from a flag on the book. With one source, the status and the history cannot disagree.
- **The database enforces the rules, and the models repeat them.** NOT NULL columns, unique indexes, CHECK constraints (6-digit numbers, a return not before the borrowing), length limits on titles and authors, foreign keys, and a partial unique index that allows one current loan per book. The validations give readable errors; the constraints hold even when requests race.

### API

- **Borrowing and returning are actions on the book** (`POST /books/:serial_number/borrow` and `/return`), as at a library desk.
- **Returning needs no card number.** The book's current loan is known, whoever brings the book back.
- **Errors have two shapes and a precise status.** `{"error": "..."}` when the request cannot be served, and `{"errors": {...}}` with the messages of each attribute when the data is invalid. `400` for a malformed request, `404` for an unknown book or card number, `409` when the book's state does not allow the operation, and `422` for invalid data.
- **Parameters are strict.** `POST /books` takes only its three attributes, and `card_number` must be a single value. An array would otherwise turn into an SQL `IN` and lend the book to whichever of its cards matched first.
- **Lists come in pages, numbered.** The catalogue and a book's history grow without limit; `page` and `per_page` are the simplest scheme to use and to explain. The page is described in the body, where it is seen without reading headers.
- **Invalid pagination values get `400`** rather than being quietly corrected, so a client's mistake shows at once. Past the last page the list is simply empty.
- **Ties have a fixed order.** Loans borrowed at the same moment are ordered by when they were recorded, so pages never repeat or skip a loan.
- **No N+1 queries.** The list preloads the current loans and their readers, and the history preloads the readers. The specs count the queries.
- **Concurrent requests are safe.** Borrowing, returning and deleting lock the book's row, so two requests for the same book run one after the other. When two requests add the same serial number at once, the unique index lets one through and the other gets `422`, not `500`.

### Reminders

- **A daily job run by Solid Queue in its own container.** It is Rails 8's default job backend: jobs are stored in PostgreSQL and survive restarts, and the schedule does not depend on the web server. Its tables are in the app database, so there is one database to run.
- **Days are UTC calendar days.** "Due in 3 days" counts dates, not hours. The cost: for a loan made just after Polish midnight, the reminder can come a day early by the Polish calendar.
- **Each reminder goes out once.** The loan records when each reminder was sent, so another run the same day sends nothing.
- **A missed day is caught up.** If the job does not run 3 days before the due date, the next run still sends the due-soon reminder. Its text names the date, so it stays true.
- **A duplicate rather than a lost reminder.** A reminder is recorded right after it is queued. If recording fails, the next run queues it again.
- **Mails are plain text, logged and written to files in development.** The task asks for a log or a preview, not real delivery. The `jobs` service logs to standard output, so each mail shows in full in `docker compose up`; previews are in the browser.

### Setup

- **Few gems.** Rails in API-only mode, `pg`, `puma`, `bootsnap`, `solid_queue` and `haml`, plus RSpec and FactoryBot for the tests. Nothing for features the task does not need.
- **Docker Compose runs the development environment.** It needs no secrets, and it serves the mail previews. Production would need a `SECRET_KEY_BASE` and a mail server, which nobody would run for this task. It is not a production setup.
- **PostgreSQL is published on localhost:5433**, so it does not clash with a PostgreSQL installed on the host.

## Limitations and ideas

- **Readers only come from the seeds.** Next: endpoints to add and edit readers, and to list a reader's loans.
- **A deleted book's history is not reachable through the API**, only in the database. Next: a way for staff to list deleted books and their history.
- **No overdue loans.** A late book shows only as a past `due_at`. Next: an `overdue` status in the list, a list of overdue loans, and reminders after the due date.
- **The due-today reminder can be lost.** If `jobs` does not run at 8:00 UTC on the due date, that reminder is not sent later; only the due-soon one is caught up. Reminders of overdue loans would cover it.
- **One time zone, UTC**, for the reminders' calendar days. Next: the library's own time zone.
- **No search or filters** in the list of books. Next: by title, author and status.
- **No authentication**, as the task allows. Next: accounts for staff, with tokens.
- **A development setup only.** Docker Compose runs the development environment, and mails go to the log and to files. Next: a production image, its secrets, and a mail server.
