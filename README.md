# Advanced Software Design & Architecture (ASDA) · Practices

PDP Level 6 (`70727U`) practice repository in **Dart**.

## Practices

- [`p3/`](./p3) — **P03:** Hotel booking domain and UML workshop (v1 in-memory Dart app, `docs/requirements.md`, `docs/design-notes.md`, `docs/diagrams.drawio`)
- [`p4/`](./p4) — **P04:** Refactor a reservation design (SOLID SRP/DIP/OCP/ISP/LSP, interfaces, R6, 8 unit tests, and `Classes - after` UML page)
- [`p5/`](./p5) — **P05:** Hotel domain and context boundaries (`docs/quality-scenarios.md`, `docs/contexts.md`, `Context map` page in `docs/diagrams.drawio`; P04 Dart code unchanged)
- [`p6/`](./p6) — **P06:** Modular-monolith architecture review (4 Dart modules under `lib/`, 3 architecture border tests + 8 behavior tests, `docs/adr-001-modular-monolith.md`, `Modules` UML page)
- [`p7/`](./p7) — **P07:** Capacity and API design studio (`docs/capacity.md`, `docs/openapi.yaml`, `docker-compose.yml` + `db/init.sql`, `shelf` HTTP API + PostgreSQL stores, 15 tests, and `docs/api-check.md`)
- [`p8/`](./p8) — **P08:** Cache and scale experiment (`redis:8` cache-aside with version invalidation, `GET /stats`, `tool/measure.dart`, `docs/cache-experiment.md`, `docs/adr-002-cache-availability.md`, 17 tests)
- [`p9/`](./p9) — **P09:** Protect the last seat (`btree_gist` exclusion constraint `reservations_no_overlap`, `reservation_ids` sequence, `OverlapRejected` -> `409`, `tool/race_http.dart`, `docs/interleaving.md`, `docs/adr-003-booking-concurrency.md`, 19 tests)
- [`p10/`](./p10) — **P10:** Bounded async processing (`QueuedNotificationSender`, `capacity=10`, `workers=1`, backpressure counters on `GET /stats`, `SIGINT` drain, `tool/burst.dart`, `docs/queue-trace.md`, `docs/adr-004-notification-concurrency.md`, 22 tests)
- [`p11/`](./p11) — **P11:** Request failure and safe retry (`idempotency_keys` + `Idempotency-Key` + MD5 request hash -> `201`/`422`, single DB transaction `runTx` with `SAVEPOINT`, `lib/api_retry.dart` exponential backoff + full jitter + deadline, `docs/l06-1-notes.md`, `docs/adr-005-idempotent-booking.md`, 26 tests)
- [`p12/`](./p12) — **P12:** Read replica and read-your-writes (streaming `postgres:18` replica on `:5433`, `db/pg_hba.conf`, `GET /reservations/{id}`, `Hotel-Read-From`, `ReadYourWrites` 5s `hotel-wrote-at` cookie, primary fallback, `docs/replica-lag.md`, `docs/l06-2-notes.md`, `docs/adr-006-read-replica.md`, `OpenAPI 1.4.0`, 30 tests)

## Running

```bash
# P03
cd p3 && dart run bin/hotel_booking.dart

# P04
cd p4 && dart test && dart run bin/main.dart

# P05 (verify unchanged P04 code + 8 tests)
cd p5 && dart test && dart run bin/main.dart

# P06 (11 tests = 8 behavior + 3 architecture border checks)
cd p6 && dart test && dart run bin/main.dart

# P07 (15 tests + PostgreSQL HTTP API on :5080)
cd p7 && dart test && dart run bin/main.dart --demo

# P08 (17 tests + PostgreSQL & Redis HTTP API on :5080)
cd p8 && dart test && dart run bin/main.dart --demo

# P09 (19 tests + DB exclusion constraint preventing double booking)
cd p9 && dart test && dart run bin/main.dart --race

# P10 (22 tests + bounded notification queue with graceful shutdown drain)
cd p10 && dart test

# P11 (26 tests + idempotency key & bounded retry with full jitter/deadline)
cd p11 && dart test

# P12 (30 tests + streaming read replica & 5s read-your-writes cookie routing)
cd p12 && dart test
```
