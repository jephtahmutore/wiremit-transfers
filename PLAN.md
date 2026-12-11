# Change plan

Each change has a code and is one commit (one patch). Headlines say what a user will notice
and end in "(for review)". Each commit message lists what changed, how it worked before,
and the test that proves it.

| Code | Change (what users will notice) |
|---|---|
| SETUP | Project skeleton and this plan. Tagged `dev1`. |
| DB-1 | Customers, recipients and transfers are stored in PostgreSQL, and the database refuses bad data |
| DB-2 | Sample data: 4 customers, 5 recipients, 12 transfers with mixed statuses and dates |
| DB-3 | Three reports: stale PENDING transfers, monthly totals per customer, customers who never sent |
| F1 | The fee is 3% with a USD 2.00 minimum, correct to the cent |
| API-1 | `GET /health` says ok, or 503 if the database can't be reached |
| API-2 | `POST /transfers` creates a PENDING transfer and explains bad input with a 400 |
| API-3 | `GET /transfers/{id}` shows one transfer, or 404 |
| API-4 | `PATCH /transfers/{id}/cancel` cancels a PENDING transfer, or 409 |
| API-5 | `GET /customers/{id}/transfers` lists newest first, with `?status=` |
| API-6 | Customers, recipients and fee quote endpoints for the app |
| OPS-1 | `docker compose up` starts PostgreSQL and the API with one command |
| OPS-2 | GitHub Actions runs every test on every push |
| UX-1 | The Flutter app can talk to the API |
| UX-2 | The app lists transfers, filters by status and cancels PENDING ones |
| UX-3 | The app sends money and shows the fee as you type |
| UX-4 | The app uses Wiremit's colours and look (green, ink and cream, square buttons, rounded cards) |
| UX-5 | The app is redesigned like wiremit.com: pill buttons that press and slide, a dark summary panel with a green glow, cards that slide in one by one, a recipient picker, quick amounts and a success screen |
| UX-6 | The app looks like a premium wallet: stacked account cards you tap or swipe, round quick actions, a spending card with a status breakdown, and a floating pill bar |
| UX-7 | Dark Wiremit theme: deep ink background, green gradient account card, cream text, bright status colours, amounts with big numbers and small cents, friendlier dates and transfer numbers |
| UX-8 | Every button tested and polished: bundled Plus Jakarta Sans font, lighter text on dark, light snackbars, quick amounts in one aligned row, full recipient names |
| UX-9 | Responsive layout and a Send button that is always in view: one centred column on phones and tablets, two columns on laptops, Send pinned to the bottom |
| UX-10 | Secondary buttons are white with ink icons (Back, plus, Switch, Pending, Refresh, quick amounts, Keep it), so they stand out on the dark page |
| UX-11 | Easier navigation: the bottom bar shows names under its icons (Home, Send, Refresh) and Back is a white button that says Back |
| UX-12 | Back stands out: the send screen has a light bar across the top with a dark Back button on it |
| UX-13 | Filters fit on one line: the Cancelled filter button is removed; cancelled transfers still show under All |
| DOC-1 | README: setup, tests, decisions and next steps |

## Release process

1. Make each change as one commit on top of `dev1`.
2. `git format-patch dev1 -o patches/` gives numbered files `0001-...`, `0002-...`.
3. `release-manifest.json` lists each patch's number, code and headline, in order.
4. The branch owner applies them with `git am patches/*.patch`, then runs the tests before pushing.
5. GitHub Actions runs the tests again on every push.
