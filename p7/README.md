# Hotel Booking App · P07 (HTTP API & PostgreSQL)

**P07** exposes the **P06** modular monolith over an HTTP API (`shelf` + `shelf_router`), adds an OpenAPI 3.1 contract, estimates capacity, and persists rooms and reservations in **PostgreSQL 18** (`docker-compose.yml` + `db/init.sql`) following **L04** and **P07**.

## Commands

```bash
# Start PostgreSQL 18 in Docker
docker compose up -d

# Run all 15 tests (8 behavior + 3 architecture + 4 API)
dart test

# Run in-memory demo or race reproduction
dart run bin/main.dart --demo
dart run bin/main.dart --race

# Run HTTP API server on http://localhost:5080 (against PostgreSQL)
dart run bin/main.dart

# Stop PostgreSQL (keeping volume data for P08)
docker compose down
```
