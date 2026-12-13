# Hotel Booking App · P08 (Redis Cache & Measurement)

**P08** measures free-room search latency and database query cost via `GET /stats` and `tool/measure.dart`, adds **Redis 8** cache-aside (`TTL 30 s`) with versioned invalidation (`availability:version`), and records the results in `docs/cache-experiment.md` and `docs/adr-002-cache-availability.md` following **L04** and **P08**.

## Commands

```bash
# Start PostgreSQL 18 and Redis 8 in Docker
docker compose up -d
docker compose exec cache redis-cli ping

# Run all 17 tests (8 behavior + 3 architecture + 6 API)
dart test

# Run in-memory demo or race reproduction
dart run bin/main.dart --demo
dart run bin/main.dart --race

# Run HTTP API server on http://localhost:5080
dart run bin/main.dart

# In a second terminal: run 1,000-search benchmark
dart run tool/measure.dart
dart run tool/measure.dart 2026-12-31 2027-01-02

# Stop containers (keeping PostgreSQL volume data for P09)
docker compose down
```
