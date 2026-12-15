# Hotel Booking App · P10 (Bounded Async Processing)

**P10** moves slow confirmation email sending off the HTTP booking path into a bounded in-memory queue (`QueuedNotificationSender`, default `capacity=10`, `workers=1`), tracks `notificationsAccepted`, `notificationsRejected`, `notificationsCompleted`, and `notificationsQueued` on `GET /stats` (`docs/openapi.yaml` `v1.2.0`), drains queued confirmations gracefully on `SIGINT`, adds `tool/burst.dart` and 3 queue tests (`22` total), and records `docs/queue-trace.md` + `docs/adr-004-notification-concurrency.md` following **L05** and **P10**.

## Commands

```bash
# Start PostgreSQL + Redis
docker compose up -d

# Run all 22 tests (8 behavior + 3 architecture + 11 API/cache/concurrency/queue)
dart test

# Run in-memory demo or single-isolate --race check
dart run bin/main.dart --demo
dart run bin/main.dart --race

# Slow email bounded queue burst experiment (Ctrl+C drains queue gracefully)
HOTEL_EMAIL_SECONDS=1 dart run bin/main.dart
dart run tool/burst.dart
```
