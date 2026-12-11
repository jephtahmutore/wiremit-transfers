# Wiremit Transfers Service

First version of Wiremit's transfers service: customers send USD to recipients they have saved.
Wiremit charges **3% of the amount, minimum USD 2.00**, and the customer pays the amount plus the fee.
Amounts must be between **USD 10.00 and USD 1,000.00**.

Built by Jeddidah Mutore Jephtah for the Graduate Trainee (Engineering) take-home practical.

| Part | Where |
|---|---|
| Task 1: database | [`schema.sql`](schema.sql), [`seed.sql`](seed.sql), [`queries.sql`](queries.sql), tests in [`tests/test_schema.py`](tests/test_schema.py), [`test_seed.py`](tests/test_seed.py), [`test_queries.py`](tests/test_queries.py) |
| Task 2: fee fix | [`app/fees.py`](app/fees.py), [`tests/test_fees.py`](tests/test_fees.py) |
| Task 3: API | [`app/main.py`](app/main.py), one test file per endpoint in [`tests/`](tests) |
| Task 4: run anywhere | [`Dockerfile`](Dockerfile), [`docker-compose.yml`](docker-compose.yml), [`.env.example`](.env.example), [`.github/workflows/ci.yml`](.github/workflows/ci.yml) |
| My focus: Flutter app | [`mobile/`](mobile) |
| How the work was planned and delivered | [`PLAN.md`](PLAN.md), section 9 below |

**Stack:** Python 3.13, FastAPI, PostgreSQL 16 (plain SQL through psycopg), pytest, Docker, GitHub Actions, Flutter.

```
Flutter app ──HTTP/JSON──▶ FastAPI (app/main.py) ──SQL──▶ PostgreSQL
                              │
                              └── app/fees.py (the one place the fee rule lives)
```

---

## 1. Start the service

You need Docker Desktop (or Docker Engine with the compose plugin).

```bash
git clone https://github.com/jephtahmutore/wiremit-transfers.git
cd wiremit-transfers
cp .env.example .env          # then set DB_PASSWORD in .env to anything you like
docker compose up --build
```

That one command starts PostgreSQL, loads `schema.sql` and `seed.sql`, waits for the database to be healthy, and starts the API.

* API: http://localhost:8000
* Interactive docs (try every endpoint in the browser): http://localhost:8000/docs
* Health: http://localhost:8000/health

The sample data loads only the first time the database volume is created. To start again from clean sample data:

```bash
docker compose down -v && docker compose up --build
```

### Try it

```bash
# Create a transfer (201)
curl -X POST localhost:8000/transfers -H "Content-Type: application/json" \
  -d '{"customerId": 1, "recipientId": 1, "amount": 250}'

# Invalid amount (400)
curl -X POST localhost:8000/transfers -H "Content-Type: application/json" \
  -d '{"customerId": 1, "recipientId": 1, "amount": 5}'

# Recipient that belongs to another customer (400)
curl -X POST localhost:8000/transfers -H "Content-Type: application/json" \
  -d '{"customerId": 1, "recipientId": 3, "amount": 50}'

curl localhost:8000/transfers/1                         # one transfer (404 if missing)
curl -X PATCH localhost:8000/transfers/3/cancel         # cancel a PENDING transfer
curl -X PATCH localhost:8000/transfers/1/cancel         # 409: it is PAID
curl "localhost:8000/customers/1/transfers?status=PENDING"
```

### Run the three reporting queries

```bash
docker compose exec db psql -U wiremit -d wiremit -f /sql/queries.sql
```

(Use the `DB_USER` and `DB_NAME` from your `.env` if you changed them.)

---

## 2. Run the tests

**In Docker** (nothing to install):

```bash
docker compose run --rm tests
```

**On your machine** (Python 3.12+ and a running PostgreSQL, for example the one from compose on port 5433):

```bash
pip install -r requirements-dev.txt
DB_HOST=localhost DB_PORT=5433 DB_USER=wiremit DB_PASSWORD=<your password> pytest -v
```

There are 77 Python tests. They run against a real PostgreSQL database called `wiremit_test`, which they create if needed.
Before each test they reload `schema.sql` and `seed.sql`, so every test starts from the same data.
They cover the database rules (`test_schema.py`), the sample data (`test_seed.py`), the three reports run straight
from `queries.sql` (`test_queries.py`), the fee (`test_fees.py`) and every endpoint (one file each).

**Flutter tests:**

```bash
cd mobile && flutter pub get && flutter test
```

`mobile/test/buttons_test.dart` taps every button in the app (switch, filters, pending, refresh, cancel and keep,
plus, back, quick amounts, recipients, send, back to transfers) against a fake server that remembers changes,
and checks each one does its job.

**CI:** [`.github/workflows/ci.yml`](.github/workflows/ci.yml) runs on every push:

1. API tests against a PostgreSQL service container, after running all three SQL files.
2. Flutter `analyze` and `test`.
3. A Docker job that runs `docker compose up --build --wait`, calls the live API (a valid and an invalid transfer), and runs the tests inside Docker.

---

## 3. API

All JSON uses camelCase. Money is returned as strings with two decimals (`"103.00"`), so no client turns it into a rounded float.

| Method and path | Success | Errors |
|---|---|---|
| `GET /health` | 200 `{"status": "ok"}` | 503 if the database can't be reached |
| `POST /transfers` body `{customerId, recipientId, amount}` | 201 with the saved PENDING transfer | 400: missing or wrong fields, amount outside 10 to 1,000 or more than 2 decimals, unknown customer, recipient not the customer's |
| `GET /transfers/{id}` | 200 | 404 |
| `PATCH /transfers/{id}/cancel` | 200 with status CANCELLED | 404 if missing, 409 if not PENDING |
| `GET /customers/{id}/transfers?status=` | 200, newest first | 404 unknown customer, 400 unknown status |

Extra endpoints I added for the Flutter app: `GET /customers`, `GET /customers/{id}/recipients`, and `GET /fees?amount=100`
(a fee quote, so the app shows exactly what the server will charge).

Example 400 response:

```json
{
  "detail": "amount must be between USD 10.00 and USD 1,000.00",
  "errors": [{"field": "amount", "message": "amount must be between USD 10.00 and USD 1,000.00"}]
}
```

---

## 4. The Flutter app (where I chose to focus)

`mobile/` is a small Flutter app that uses the API:

* **Transfers screen:** laid out like a wallet app. The customer's Wiremit account card sits on a stack of cards;
  tap or swipe it to switch customer. Round quick actions (Send money, Switch, Pending, Refresh) sit under it, then a
  spending card: sent this month counting up, a paid-versus-pending bar, and a breakdown of every status with its
  share. Recent transfers follow, with a pill switch to filter by status. Tap a PENDING transfer to cancel it from a
  sheet that slides up. A floating ink pill bar sits at the bottom.
* **Send money screen:** pick one of the customer's saved recipients from a row of cards, type an amount or tap a
  quick amount, and see the fee and total as you type (fetched from `GET /fees`, so the fee rule exists in one place only). The Send button only turns on
  once the server has accepted the amount, and any 400 message from the server is shown on the screen.

**Look:** the app uses Plus Jakarta Sans (bundled in `mobile/fonts`, SIL Open Font License), a free geometric font
close to the one on wiremit.com, and a dark theme built only from Wiremit's palette on wiremit.com: deep ink (`#022731`) backgrounds and cards,
cream (`#FAF8F5`) text, and Wiremit green (`#17CF17`) as the light that draws the eye, from the green-to-teal account card
to the selected filter and the main buttons. Amounts are shown like a banking app: a small "USD", the whole number large,
the cents smaller, with equal-width digits so columns line up and the monthly total doesn't jitter while it counts up.
Dates read "10 Dec, 21:05" and every transfer shows its number (#0003). Pill buttons shrink when pressed and their arrow
slides; lists arrive one card after another. Colours live in [`mobile/lib/theme.dart`](mobile/lib/theme.dart), the
moving parts in [`mobile/lib/widgets.dart`](mobile/lib/widgets.dart).

**Responsive:** on phones the app is one column. On tablets and wide windows the column stays phone width and
centred, and from 900 px wide the home screen splits into two columns: the account on the left, transfers on the
right. On the send screen the Send button is pinned to the bottom, so it is always in view. `mobile/test/responsive_test.dart`
checks a 360 px phone, a 430 px phone, an 820 px tablet and a 1366 px laptop window.

Run it (with the API running):

```bash
cd mobile
flutter create . --platforms=web,android   # first time only: adds the platform folders
flutter pub get
flutter run -d chrome --dart-define=API_URL=http://localhost:8000
# Android emulator: flutter run --dart-define=API_URL=http://10.0.2.2:8000
```

**Why I focused here:** I have built Flutter apps before, including EcoPay, a remittance app, so this is where I
can add the most. A transfers API is only useful when a customer can see what they will pay before they send,
and can see and cancel what they have sent. Building the app also tested the API from a client's side, which is
why I added the recipients and fee quote endpoints.

---

## 5. Decisions

* **The database protects itself, not just the API.** A composite foreign key `(recipient_id, customer_id)`
  means PostgreSQL refuses a transfer to another customer's recipient, even if the API had a bug.
  CHECK constraints enforce the amount limits, the allowed statuses, a fee of at least 2.00, and `total = amount + fee`.
* **Cancelling is one statement:** `UPDATE ... SET status = 'CANCELLED' WHERE id = $1 AND status = 'PENDING'`.
  If a cancel and a payment arrive at the same moment, only one can win. Checking first and updating second would leave a gap.
* **Money is exact.** `NUMERIC(12,2)` in the database and `Decimal` in Python, never floats. The fee rounds half up to cents.
* **The server decides the fee.** The client sends only customer, recipient and amount. A `fee` or `status` in the body is ignored (there is a test for this).
* **Plain SQL instead of an ORM.** The schema lives in one file, `schema.sql`, which both Docker and the tests load, so there is no second copy of the schema to fall out of sync.
* **Tests use a real PostgreSQL**, not SQLite or mocks, so they test the real constraints and SQL.
* **Indexes match the queries:** `(customer_id, created_at DESC)` for a customer's transfers, and a partial index on PENDING transfers for the "older than 1 hour" report.

## 6. Assumptions

* Query (b), "total amount and fees this month", counts PENDING and PAID transfers and leaves out FAILED and CANCELLED, because no money moved and no fee was earned.
* "This month" is the calendar month in the database's time zone. Docker sets it to Africa/Harare.
* Amounts may have at most 2 decimal places; `100.555` is rejected rather than silently rounded.
* `?status=` is not case sensitive (`pending` works).
* Bad input in the URL or body (for example `/transfers/abc`) returns 400. An unknown customer on `POST /transfers` is 400 (as the brief says), but on `GET /customers/{id}/transfers` it is 404, because there the customer is the resource being asked for.
* There is no login yet, so any caller can see any customer's transfers. That would be the first thing to add (see below).

## 7. What I would do next

1. **Authentication**, so a customer can only see and create their own transfers.
2. **Idempotency keys** on `POST /transfers`, so a retry after a timeout can't send the same money twice.
3. **The PENDING to PAID / FAILED flow**, driven by the payment partner's callback, with an audit table recording every status change.
4. **Pagination** on the transfers list, and a connection pool instead of one connection per request.
5. **Migrations** (for example Alembic) instead of one `schema.sql`, once the schema starts changing.
6. **Flutter:** a state management package such as Provider once the app grows, a transfer detail screen, and a release build.

## 8. Not finished

Everything in Tasks 1 to 4 is done. The Flutter app has no platform folders committed (`flutter create .` adds them, as above), and it has no login.

I used AI assistance while building this, which the brief allows. I have gone through every line and can explain it.

## 9. How the work was delivered

I planned the work as a list of changes, each with a code (see [`PLAN.md`](PLAN.md)), and made each change as
one commit with its own test. Every commit message has a plain English headline ending in "(for review)",
then what changed, how it worked before, and the test that proves it. `git log --oneline` reads as the plan:

```
SETUP  DB-1  DB-2  DB-3  F1  API-1 ... API-6  OPS-1  OPS-2  UX-1  UX-2  UX-3  DOC-1
```

The commits after the `dev1` tag were exported with `git format-patch dev1 -o patches/`, listed in order in
`release-manifest.json`, and applied to this repository with `git am`, running the tests before pushing.
