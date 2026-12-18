# P03 design notes

## Why design before code
Low-level design decides the classes of an app, what data and methods each class keeps, and who calls whom before anyone starts typing code. Following L02, putting rules in one place (such as `DateRange.overlaps()`) prevents duplicating checks across the guest website and the reception desk, keeps high cohesion and low coupling, and gives a shared diagram that is cheap to change before code is written.

## Where the methods live
- `Cancel()` (`cancel()` in Dart) belongs on `Reservation`, because `Reservation` owns the `status` attribute (`Confirmed` / `Cancelled`) and encapsulation means only `Reservation` should guard and mutate its own status transition.
- `HasOverlap()` (`hasOverlap()` in Dart) belongs on `ReservationStore`, because `ReservationStore` encapsulates the collection `_rows` of saved reservations and loops over them asking each `Reservation.blocks(room, stay)` whether it holds a `Confirmed` clash on that room and night.
- `Reservation` does not inherit from `Room` because a reservation is not a kind of room; instead, `Reservation` references `Room` (`0..* —— 1`) and owns its `DateRange` via composition (`Reservation 1 ◆—— 1 DateRange`).

## Activity traces
- **Omar, R7, 13–15 November:** Omar asks for R7 on 13–15 November, while Maya has 12–14. First diamond: is check-out after check-in? Yes. Second diamond: does a Confirmed booking share a night? Yes, the 13th. The request ends at “Unavailable · save nothing”.
- **Nora, R7, 14–16 November:** Nora asks for R7 on 14–16 November, while Maya has 12–14. First diamond: is check-out after check-in? Yes. Second diamond: does a Confirmed booking share a night? No (half-open `12–14` covers the nights of the 12th and 13th, while `14–16` covers the 14th and 15th). The request flows through “Save the reservation as Confirmed” and “Send the confirmation email” and ends at “Accepted + reservation id” (`Accepted R102`).
- **Omar, R8, 15–15 November:** Omar asks for R8 on 15–15 November. First diamond: is check-out after check-in? No (the 15th is not after the 15th). The request does not reach the second diamond and ends immediately at “InvalidDates · save nothing”.

## Prediction
- Expected line for Nora: `Nora books R7 14-16 Nov: Accepted R102` (Maya's stay ends on the 14th and does not share a night with `14–16`, and since `R101` is the first saved reservation, `store.count` is `1`, producing id `R102`).

## The race
- **Prediction:** When Maya and Omar both book R7 for 12–14 November at the same moment, R7 will end up with **2** `Confirmed` reservations (`R101` and `R102`), breaking the `R3` invariant.
- **Observation:** Both requests checked the store while it was still empty and both saved a `Confirmed` reservation for R7 on 12–14 November (`Maya: Accepted R101`, `Omar: Accepted R102`, `Confirmed reservations for R7 on 12-14 Nov: 2`). In `BookingService.reserve()`, the race window appears between the check `store.hasOverlap(room, stay)` and the write `store.save(reservation)` (widened here by `await Future<void>.delayed(slowStep)`).

# P04 design notes

## Refactoring
Refactoring changes how code is organised—splitting one file into separate libraries and putting dependencies behind interfaces—while keeping every observable behaviour identical.

Must stay the same:
- **The tests from Step 2:** All 6 still pass after every move.
- **The demo output:** The same nine lines as in P03.
- **The race demo:** Still “Double booking!”: refactoring does not fix bugs.

## What our code breaks
- `BookingService` asks for exactly `ReservationStore` (D: dependency inversion). In P07 we would have to edit `BookingService` just to use a database.
- `BookingService` asks for exactly `EmailSender` (D and O: dependency inversion and open–closed). Adding SMS confirmations or substituting a failing sender in a test would require editing `BookingService` directly.
- All nine classes lived in one file (S: single responsibility), mixing domain rules, in-memory storage, notification simulation, and CLI wiring together.

## Proof
- **tests:** `dart test` passed all **8** tests (`00:00 +8: All tests passed!`: the 6 characterization tests plus R6 `'a failed confirmation keeps the booking'` and `'SMS confirmations need no change to BookingService'`).
- **demo:** `dart run bin/main.dart` printed the exact same 9 lines as P03.
- **race:** `dart run bin/main.dart --race` still showed `Double booking! Both requests checked before either one saved.` (`Confirmed reservations for R7 on 12-14 Nov: 2`).

# P06 design notes

## Before
- **tests:** `8` passing P04 tests (`00:00 +8: All tests passed!`).
- **demo:** `9` demo lines (`R7, R8`, `Accepted R101`, `Unavailable`, `Accepted R102`, `InvalidDates`, `R8`, `True`, `R7, R8`, `Confirmation emails sent: 2`).
- **race:** Still double-books (`Confirmed reservations for R7 on 12-14 Nov: 2`, `Double booking! Both requests checked before either one saved.`).

## Modules

| Module | Public contract (others may use) | Internal code (only the module, the wiring and the tests) |
|---|---|---|
| Rooms | Room, the room catalog promise | InMemoryRoomCatalog |
| Reservations | BookingService, BookingResult, Reservation, DateRange, Guest, ReservationStatus, the store promise | InMemoryReservationStore |
| Payments | PaymentStatus, the payment service promise | SimulatedPaymentService |
| Notifications | Confirmation, the notification sender promise | EmailNotificationSender, SmsNotificationSender |

## Architecture rules
1. Reservations uses only the public contracts of other modules. (BookingService may use the Notifications contract, never the email sender.)
2. Rooms does not depend on any other module. (Rooms knows nothing about reservations, money or messages.)
3. Payments and Notifications do not depend on Reservations. (Arrows point one way from Reservations outwards; no dependency circle.)

## Broken on purpose
- Temporarily added `import 'package:hotel_booking/notifications/src/email.dart';` to `lib/reservations/src/booking.dart`: `dart test` failed with `+10 -1: Some tests failed.` on `'Reservations uses only the public contracts of other modules'`, reporting `lib/reservations/src/booking.dart imports package:hotel_booking/notifications/src/email.dart`. Removed the forbidden import and verified all `11` tests pass again.

## After
- **tests:** `11` green tests (`00:00 +11: All tests passed!`: the `8` booking behaviour tests from P04 plus `3` architecture border tests in `test/architecture_test.dart`). Matches `## Before` with zero behaviour regressions.
- **demo:** `dart run bin/main.dart` prints the exact same `9` lines as `## Before` (`R7, R8`, `Accepted R101`, `Unavailable`, `Accepted R102`, `InvalidDates`, `R8`, `True`, `R7, R8`, `Confirmation emails sent: 2`).
- **race:** `dart run bin/main.dart --race` still shows `Double booking! Both requests checked before either one saved.` (`Confirmed reservations for R7 on 12-14 Nov: 2`), matching `## Before` (deferred to `P09`).

# P07 design notes

## API decisions
- **Room order and pagination:** `GET /rooms/availability` returns free rooms sorted in text (lexicographical) order of room number (`R10` comes before `R7`) and uses cursor pagination (`limit` 1–100, `after` = previous page's `next`) so inserting/booking rooms between page fetches does not skip rooms.
- **Problem details (RFC 9457):** Every `4xx` error returns `application/problem+json` with `{ "title", "status", "detail" }`; clients branch on the stable `title` (`Unavailable`, `InvalidDates`, `UnknownRoom`, `InvalidRequest`, `NotFound`), while `detail` is human-readable text.
- **Room `type` is catalog data, not an enum:** `Room.type` is plain text read from the `rooms` table (`Standard`, `Deluxe`, etc.), so adding a new room category requires no API schema break.

## API tests
- `GET /rooms/availability?checkIn=2026-11-12&checkOut=2026-11-14` → `200` with JSON listing `R7` (`Standard`), `R8` (`Deluxe`), and `next: null`.
- `POST /reservations` (Maya, `R7`, `12–14 Nov`) → `201` (`Accepted` `R101`), followed by `POST /reservations` (Omar, `R7`, `13–15 Nov`) → `409` with `title: "Unavailable"`.
- `POST /reservations` (`checkIn: 2026-11-12`, `checkOut: 2026-11-12`) → `400` (`application/problem+json`) with `title: "InvalidDates"`.
- `DELETE /reservations/R101` → `204` on the first call, then `404` with `title: "NotFound"` on the second call.

## After
- **Checks:** `15` green tests (`00:00 +15: All tests passed!`: `8` booking behaviour + `3` architecture border + `4` HTTP API tests); `--demo` prints the unchanged `9` lines and `--race` still double-books (`Confirmed reservations for R7 on 12-14 Nov: 2`).
- **Seven API answers (`docs/api-check.md`):** All seven requests against PostgreSQL (`200`, `201` `R101`, `409` `Unavailable`, `400` `InvalidDates`, `200` `R8` only, `204`, `404` `NotFound`) matched byte-for-byte (✓).
- **Restart check:** Booked `R102` (`201`), stopped and restarted the server on `localhost:5080`, and verified `GET /rooms/availability` still returned only `R8` (`psql` showed `R101 | Cancelled` and `R102 | Confirmed`).

# P08 design notes

## Cache rule
Booking never reads the cache: `POST /reservations` and `DELETE /reservations/<id>` always read and write PostgreSQL (the source of truth), and only raise `availability:version` in Redis after PostgreSQL saves.

## After
- **Checks:** `17` green tests (`00:00 +17: All tests passed!`: `8` booking behaviour + `3` architecture border + `6` HTTP API/cache tests); `--demo` prints the unchanged `9` lines and `--race` still double-books (`Confirmed reservations for R7 on 12-14 Nov: 2`).
- **Measurements (`docs/cache-experiment.md`):** Without cache, `1,000` searches cost `2,000` PostgreSQL queries (`Average: 2.1 ms`, `p95: 3.2 ms`, `Total: 2.1 s`); with Redis cache-aside (`TTL 30 s`), `1,000` searches cost `2` PostgreSQL queries and `999` cache hits (`Average: 1.6 ms`, `p95: 2.2 ms`, `Total: 1.6 s`), removing `1,998` of `2,000` database queries.
- **Stale result and fix:** Before invalidation, a second search within `30 s` can return a stale `R7, R8` copy while `POST /reservations` still rejects double bookings (`409 Unavailable`) from PostgreSQL; incrementing `availability:version` after every `Accepted` booking (`201`) and successful cancel (`204`) immediately switches searches to `availability:v1:...` returning only `R8`.

# P09 design notes

## After
- **Checks:** `19` green tests (`00:00 +19: All tests passed!`: `8` booking behaviour + `3` architecture + `8` HTTP API/cache/concurrency tests); `dart analyze` reports `No issues found!`; `--demo` prints the unchanged `9` lines; and `--race` now reports `Maya: Accepted R101`, `Omar: Unavailable`, `Confirmed reservations for R7 on 12-14 Nov: 1`, `Only one guest has R7.`.
- **1-instance & 2-instance HTTP race (`tool/race_http.dart`, `HOTEL_SLOW_STEP=1`):** Both single-instance (`:5080`) and two-instance (`:5080` + `:5081` sharing PostgreSQL) races returned `Maya -> 201 Created` (`R101`) and `Omar -> 409 Conflict` (`Unavailable`), leaving `Confirmed reservations for R7 on 12-14 Nov: 1` (`CORRECT: one booking was accepted and one was refused.`).
- **Direct `psql` enforcement:** `pg_constraint` confirms `reservations_no_overlap` (`EXCLUDE USING gist`), `reservations` has only `R101` (`Confirmed`) for `R7`, and a direct `INSERT` for `R7` (`13–15 Nov`) was refused with `ERROR: conflicting key value violates exclusion constraint "reservations_no_overlap"`.

# P10 design notes

## Concurrency model choice
- **Rejected — Actor per room:** Serializing per room in process actors moves the booking uniqueness rule out of PostgreSQL (undoing `ADR-003`) and adds multi-mailbox machinery when sending an email has no cross-booking domain rules.
- **Rejected — Reactive pipeline:** Useful when chaining backpressure across multiple transformation stages, whereas sending a confirmation email has only one fire-and-forget stage.
- **Rejected — Fork-join / parallel streams:** Splits one computation into sub-tasks and waits for all of them before replying; here nobody waits for the email after committing the room.
- **Rejected — Structured concurrency:** Ties child task lifetime to the initiating request scope, which would keep the HTTP request open until the slow email finishes instead of letting the email outlive the request.
- **Rejected — Software transactional memory (STM):** Coordinates lock-free transactions across multiple pieces of shared mutable state; here there is no shared state to compose beyond a single bounded FIFO queue on one isolate.
- **Kept — Bounded in-memory queue with one worker and counted rejections:** Chosen because a fire-and-forget stage that outlives the request only needs backpressure (`capacity = 10`, `workers = 1`) and visible `GET /stats` counters (`accepted`, `rejected`, `completed`, `queued`), while accepting that in-memory queued jobs still vanish on `kill -9` or crash (fixed later by the `P17` transactional outbox).

## After
- **Checks (`dart analyze` & `dart test`):** `Analyzing p10... No issues found!`; `22` green tests (`00:00 +22: All tests passed!`: `8` booking behaviour + `3` architecture + `11` HTTP API/cache/concurrency/queue tests); `--demo` prints the unchanged `9` lines (`Confirmation emails sent: 2`); `--race` prints `Only one guest has R7.`.
- **Docker + HTTP burst & backpressure (`tool/burst.dart`, `HOTEL_EMAIL_SECONDS=1`):**
  - Synchronous baseline before queue: `30` bookings took `30.7 s` (`Slowest booking: 1107 ms`).
  - Queued single booking (`capacity=10`): `POST /reservations` returned `201 Created` in `0.030733 s`; `GET /stats` showed `notificationsAccepted: 1` immediately and `notificationsCompleted: 1, notificationsQueued: 0` after `2 s`.
  - Unbounded (`HOTEL_QUEUE_CAPACITY=10000`): `30` bookings took `0.2 s` (`Slowest booking: 82 ms`), `GET /stats` showed `notificationsAccepted: 30, notificationsRejected: 0, notificationsQueued: 29`.
  - Bounded default (`capacity=10, workers=1`): `30` bookings took `0.2 s` (`Slowest booking: 80 ms`), `GET /stats` showed `notificationsAccepted: 11, notificationsRejected: 19, notificationsCompleted: 0, notificationsQueued: 10`, and after `12 s` drained to `notificationsCompleted: 11, notificationsQueued: 0`.
- **OpenAPI & `SIGINT` shutdown:** `GET /openapi.yaml` serves `version: 1.2.0` with all 4 `notifications*` properties on `Stats`; sending `SIGINT` mid-drain prints `Draining the notification queue...` followed by `Notification worker stopped. accepted=11 completed=11 queued=0` and exits `0`.

# P11 design notes

- **Step 1 (reproducing the bug):** Sending `POST /reservations` twice with `Idempotency-Key: k-7f3a` should return the same `201 Created` reservation and leave one row in the store; before the fix, the retry hits P09's exclusion rule and gets `409 Unavailable` for Maya's own room.
- **Step 4 (`23505` on `idempotency_keys`):** Catching only SQLSTATE `23505` (`uniqueViolation`) after `ROLLBACK TO SAVEPOINT claim_key` means a second request collided on an already-claimed `Idempotency-Key` inside PostgreSQL, so the store fetches the stored `request_hash` and `reservation_id` instead of treating the collision as a failure or booking again.

## After
- **Checks (`dart analyze` & `dart test`):** `Analyzing p11... No issues found!`; `26` green tests (`00:00 +26: All tests passed!`: `8` booking behaviour + `3` architecture + `15` HTTP API/cache/concurrency/queue/idempotency+retry tests); `--demo` prints the unchanged `9` lines (`Confirmation emails sent: 2`); `--race` prints `Only one guest has R7.`.
- **Docker PostgreSQL + HTTP verification (`db/init.sql` + `bin/main.dart`):**
  - `\d idempotency_keys` confirms primary key `idempotency_keys_pkey` on `key`.
  - Same `Idempotency-Key: k-7f3a` sent twice for Maya (`R7`, `12–14 Nov`) returned identical `201 Created` (`R101`, `request_hash = 99c8ae707a99eb75c0e74a65960b1c56`) with `1` reservation row and `1` key row.
  - Same key `k-7f3a` with room `R8` returned `422` (`IdempotencyKeyReused`); a different key `k-2` created `R102` (`201`); requests without `Idempotency-Key` kept P10 behavior (`201` / `409`).
  - Refused booking (`409 Unavailable` with `Idempotency-Key: k-refused`) rolled back `k-refused` cleanly (`0` rows left), allowing a later `k-refused` booking on `R8` (`201`, `R104`).
  - Two concurrent requests carrying `Idempotency-Key: k-race` (`HOTEL_SLOW_STEP=0.5`) both returned `201 Created` (`R105`), and `GET /openapi.yaml` serves `version: 1.3.0`.

# P12 design notes

- **Step 3 (why refresh returned `404` when the booking existed):** While replica WAL replay was paused (`pg_wal_replay_pause()`), `GET /reservations/R101` routed to `replica`, which truthfully had not replayed the primary's `INSERT` yet and returned `404 NotFound` (`Hotel-Read-From: replica`).

## After
- **Checks (`dart analyze` & `dart test`):** `Analyzing p12... No issues found!`; `30` green tests (`00:00 +30: All tests passed!`: `8` booking behaviour + `3` architecture + `19` HTTP API/cache/concurrency/queue/idempotency/replica tests); `--demo` prints the unchanged `9` lines (`Confirmation emails sent: 2`); `--race` prints `Only one guest has R7.`.
- **Docker PostgreSQL 18 replica & routing verification (`docs/replica-lag.md`):**
  - Primary (`db` `:5432`) streams `WAL` asynchronously (`streaming | async`) to read-only `replica` (`:5433`, `pg_is_in_recovery() = t`, direct `INSERT` rejected).
  - Measured lag: `0.6 ms` (`0` bytes behind) idle; `46.3 ms` reported with `25 402 160` bytes behind right after inserting `200 000` rows; `73.4 ms`, `63.9 ms`, `84.7 ms` to catch up across three bursts.
  - With `pg_wal_replay_pause()`, booking Maya returns `201` + `Set-Cookie: hotel-wrote-at=...; Max-Age=5`, Maya's read with cookie returns `200` (`hotel-read-from: primary`), cookie-free reads and reads after `6 s` return `404` (`hotel-read-from: replica`), and after `pg_wal_replay_resume()` cookie-free reads return `200` (`hotel-read-from: replica`).
  - With replica stopped in `async` mode, `GET /reservations/R101` falls back to `primary` (`200`) and bookings succeed in `0.009756 s`; under `synchronous_commit = remote_apply`, stopping `replica` stalls `COMMIT;` on `SyncRep` (`curl` `000` at `6.003310 s`, `Ali` `0` while stopped -> `1` after restart), then reset back to `async`.
  - `GET /openapi.yaml` serves `version: 1.4.0` including `GET /reservations/{id}` and `Set-Cookie`/`Hotel-Read-From` headers.
