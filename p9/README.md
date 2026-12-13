# Hotel Booking App · P09 (Protect the Last Seat)

**P09** eliminates the check-then-act write-skew double-booking race in PostgreSQL using `btree_gist` exclusion constraint `reservations_no_overlap` and sequence `reservation_ids`, maps SQLSTATE `23P01` to `OverlapRejected` -> `409 Unavailable`, adds `tool/race_http.dart` and 2 concurrency tests (`19` total), and records `docs/interleaving.md` + `docs/adr-003-booking-concurrency.md` following **L05** and **P09**.

## Commands

```bash
# Fresh DB + Redis (applies db/init.sql with btree_gist and reservation_ids)
docker compose down -v
docker compose up -d

# Run all 19 tests (8 behavior + 3 architecture + 8 API/concurrency)
dart test

# Run in-memory demo or single-isolate --race check ("Only one guest has R7.")
dart run bin/main.dart --demo
dart run bin/main.dart --race

# Live 2-instance HTTP race verification (expects 201 Created + 409 Conflict)
HOTEL_SLOW_STEP=1 dart run bin/main.dart
HOTEL_SLOW_STEP=1 HOTEL_PORT=5081 dart run bin/main.dart
dart run tool/race_http.dart http://localhost:5081
```
