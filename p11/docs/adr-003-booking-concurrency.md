# ADR-003: Protect the booking rule in the database

- Status: accepted
- Date: 2026-11-09
- Supersedes: nothing. Extends ADR-001 (the modular monolith) and ADR-002 (the cache).

## Context

The booking rule is: a room never has two Confirmed reservations covering the same night. Until now that rule lived only in `BookingService.reserve`, which checks for an overlap and then saves. With one request at a time it holds. With two requests at the same moment it does not: both read "no clash", both insert, both commit, and the room is double-booked. `tool/race_http.dart` reproduces it before the fix, and `docs/interleaving.md` has the statement-by-statement trace.

The anomaly is write skew, so Repeatable Read does not stop it, and `SELECT ... FOR UPDATE` on the reservations themselves does not stop it either: at check time there is no overlapping row to lock.

## Decision

Enforce the rule in PostgreSQL with an exclusion constraint:

```sql
CREATE EXTENSION IF NOT EXISTS btree_gist;

ALTER TABLE reservations
    ADD CONSTRAINT reservations_no_overlap
    EXCLUDE USING gist (
        room WITH =,
        daterange(check_in, check_out, '[)') WITH &&
    ) WHERE (status = 'Confirmed');
```

Also generate reservation IDs from PostgreSQL sequence `reservation_ids` (`START 101`) instead of `101 + count` so concurrent requests do not collide on the primary key before hitting the booking rule. Keep the existing pre-check in `BookingService.reserve`: the pre-check answers the ordinary case with a readable `409 Unavailable`, and when the constraint fires under concurrency, `PostgresReservationStore` maps SQLSTATE `23P01` on `reservations_no_overlap` to `OverlapRejected`, which `BookingService` turns into the same `Unavailable` (`409`).

## Alternatives considered

- **An in-process lock (or single-isolate synchronous save):** Correct with one instance and worthless with two: a second process does not share the first process's state and neither waits for the other.
- **`SELECT ... FOR UPDATE` on a guard row:** One row per room in a `room_booking_guard` table, locked at the start of every booking. Correct, and it is the repair to reach for when the rule is too complicated for a constraint. Rejected here because it serialises every booking for a room, holds the lock until commit, and needs a guard row to exist for every room forever — including rooms added later.
- **Optimistic version checking:** The same guard row with a `version` column, updated with the old version in the `WHERE`; no match means someone else booked first, so retry. Correct, and better than a lock when clashes are rare. Rejected here because it costs more code in every write path and still leaves the rule enforceable only by code that remembers to do it.
- **Serializable isolation:** Correct, and needs no schema change at all. Rejected for now because every transaction in the app would have to handle `40001` serialization failures and retry, which is a larger change than this one rule needs. Worth revisiting if we find a second write-skew rule.

## Consequences

- The rule is now true no matter which code path writes a reservation, including a `psql` session and any future endpoint or background job.
- A booking can fail with a constraint violation (`23P01`) that the app catches and maps to `409 Unavailable` (covered by unit tests).
- The constraint only covers a rule that lives inside the `reservations` table. A rule that spans tables needs one of the rejected alternatives.
- Writing a reservation also maintains a GiST index, so writes are slightly more expensive. At the capacity in `docs/capacity.md` (3.33 searches a second, a booking every few seconds) this does not matter.
- `db/init.sql` and any existing database must both be updated, because `init.sql` runs only when the database is first created; turning on the constraint requires resolving any pre-existing overlapping rows first.

## When to revisit

- When a second rule needs protecting that does not fit in one table.
- When bookings become frequent enough for the GiST index writes to show up in a measurement.
- When the app starts writing reservations from more than one service, at which point the constraint stops being an optimisation and becomes the only thing holding the rule.
