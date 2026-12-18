# Hotel Booking App · P12 (Read Replica and Read-Your-Writes)

**P12** adds an asynchronous streaming `postgres:18` read replica (`db` on `:5432`, `replica` on `:5433`, physical slot `replica`, `db/pg_hba.conf`), implements `GET /reservations/{id}` (`booking` page), routes non-transactional reads (`GET /reservations/{id}` and `GET /rooms/availability` cache misses) to the replica with primary fallback and `Hotel-Read-From` diagnostic header (`lib/api_reads.dart`, `ReadYourWrites` 5-second `hotel-wrote-at` cookie), adds 4 P12 tests (`30` total), raises `docs/openapi.yaml` to `v1.4.0`, and records `docs/l06-2-notes.md`, `docs/replica-lag.md`, and `docs/adr-006-read-replica.md`.

## Commands

```bash
# Recreate primary, replica, and Redis (runs db/init.sql slot + pg_basebackup)
docker compose down -v
docker compose up -d --wait

# Verify streaming async replication
docker compose exec db psql -U hotel -d hotel -c "SELECT client_addr, state, sync_state FROM pg_stat_replication;"
docker compose exec replica psql -U hotel -d hotel -c "SELECT pg_is_in_recovery();"

# Run all 30 tests (8 behavior + 3 architecture + 19 API/cache/concurrency/queue/idempotency/replica)
dart test

# Run the API server locally
dart run bin/main.dart
```
