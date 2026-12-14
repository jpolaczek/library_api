# Library API

A JSON API for a small library: its catalogue of books, its readers, loans of books to readers, and email reminders of due dates.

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

## Running locally

### Requirements

- **Docker** with Docker Compose v2 (the `docker compose` command). Tested with Docker 20.10 and Compose 2.10.
- **Free ports** 3000 (the API) and 5433 (PostgreSQL, on localhost only). Both can be changed, see [Changing the ports](#changing-the-ports).
- **curl**, for the examples.

Running the tests needs more: see [Running the tests](#running-the-tests).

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

Then follow the API's log with:

```sh
docker compose logs -f web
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

The `jobs` service sends the reminders every day at 8:00 UTC. In development nothing is sent: each mail is written to `tmp/mails/<recipient>` in the `jobs` container, and to its log.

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
   docker compose exec jobs bin/rails runner 'SendLoanRemindersJob.perform_later'
   ```

4. A few seconds later, read the mail:

   ```sh
   docker compose exec jobs sh -c 'cat tmp/mails/*'
   ```

- **Each reminder goes out once per loan:** running the job again sends nothing new.
- **Encoded text:** the mail is stored as sent, so non-ASCII characters appear encoded (quoted-printable, e.g. `Boles=C5=82aw`).

### Running the tests

The tests run on the host, against the PostgreSQL container.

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

This is optional. It needs the same requirements as the tests, and it uses only the database from Docker.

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

6. In another terminal, start the jobs:

   ```sh
   bin/jobs
   ```

## API

- **Bodies are JSON.** Send them with `Content-Type: application/json`. Every response is JSON.
- **Books are addressed by serial number.** A deleted book is `404` everywhere.
- **Times** are ISO 8601, in UTC.
- **Errors** look like `{"error": "Book not found"}`.
- **Validation errors** list the messages of each attribute: `{"errors": {"title": ["can't be blank"]}}`.
- **A body that is not valid JSON** gets `400 {"error": "Request body is not valid JSON"}`.

| method | path | what it does |
|---|---|---|
| `GET` | `/books` | list the books, with their status |
| `GET` | `/books/:serial_number` | show a book, with its borrowing history |
| `POST` | `/books` | add a book |
| `DELETE` | `/books/:serial_number` | delete a book |
| `POST` | `/books/:serial_number/borrow` | lend a book to a reader |
| `POST` | `/books/:serial_number/return` | take a book back |
| `GET` | `/up` | health check |

### `GET /books`

All books, ordered by serial number. Each book shows whether it is `available` or `borrowed`. A borrowed book also shows its current loan.

```sh
curl http://localhost:3000/books
```

`200` (shortened to two books):

```json
[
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
]
```

### `GET /books/:serial_number`

A book as in the list, plus `loans`: its whole borrowing history, latest first, with the reader's data. A loan with `returned_at: null` is the current one.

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
  ]
}
```

Errors:
- `404 {"error": "Book not found"}`.

### `POST /books`

Adds a book. All three attributes are required. Any other attribute is ignored.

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
