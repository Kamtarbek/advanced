# Hotel Booking App · P11 (Request Failure and Safe Retry)

**P11** makes `POST /reservations` safe to retry via `Idempotency-Key` + MD5 request hash claimed in the same PostgreSQL transaction as the booking (`idempotency_keys`, `SAVEPOINT` + `23505` handling, `422 IdempotencyKeyReused` on body mismatch, `docs/openapi.yaml` `v1.3.0`), adds bounded exponential-backoff retry with full jitter and deadline (`lib/api_retry.dart`), adds 4 new tests (`26` total), and records `docs/l06-1-notes.md` + `docs/adr-005-idempotent-booking.md` following **L06.1** and **P11**.

## Commands

```bash
# Recreate database with db/init.sql (creates idempotency_keys table)
docker compose down -v
docker compose up -d
docker compose exec db psql -U hotel -d hotel -c "\d idempotency_keys"

# Run all 26 tests (8 behavior + 3 architecture + 15 API/cache/concurrency/queue/idempotency+retry)
dart test

# Run in-memory demo or single-isolate --race check
dart run bin/main.dart --demo
dart run bin/main.dart --race
```
