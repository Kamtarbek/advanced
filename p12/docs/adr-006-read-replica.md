# ADR-006: reads that may be a moment old go to a replica

## Status
Accepted (P12)

## Context
The hotel app previously sent every read and every write to one PostgreSQL
instance. Reads far outnumber writes: every booking is preceded by searches, and
every booking page is refreshed. A second PostgreSQL that streams WAL changes
from the primary (`replica` on `:5433`) can serve reads — but it applies changes
a moment later. Measured locally on PostgreSQL 18 in Docker, the replica was
`0.6 ms` (`2.9 ms` on an earlier warm run) behind when idle and up to `84.7 ms`
(`25.4 MB` of WAL right after the insert) behind across bursts of `200 000`
rows (`docs/replica-lag.md`). A guest who books and refreshes within that
window is told her booking does not exist (`404 NotFound`) if her read lands on
an un-replayed replica.

## Decision
Writes, and every read inside a write, stay on the primary (`db` on `:5432`): the
overlap pre-check, idempotency key claim/lookup, and `INSERT`/`UPDATE` all run
in the booking transaction there (`pool.runTx`).

Reads that may be a moment old go to the replica (`replica` on `:5433`):
- `GET /rooms/availability` (on a Redis cache miss)
- `GET /reservations/{id}`

Except for a guest who has just written. A booking (`201 Created`) or a cancel
(`204 No Content`) sets the cookie `hotel-wrote-at` (`Max-Age=5`, `Path=/`,
`SameSite=Lax`, `HttpOnly`); for `5` seconds after it (`HOTEL_READ_YOUR_WRITES_SECONDS`),
that client's reads route to the primary. `5 s` is over fifty times the worst
burst lag (`84.7 ms`) measured.

If the replica is stopped, restarting, or refusing connections, `reads` catches
the PostgreSQL/connection error and asks the primary again. Every database-backed
read sets the diagnostic header `Hotel-Read-From: primary` or `replica` (Redis
cache hits omit it).

Replication stays asynchronous (`sync_state = async`).

## Consequences
The replica answers all eligible reads except those from clients that wrote in
the last five seconds. A guest always sees her own booking and cancel on the
device she made them from.

Other readers may see state up to the replica lag behind. A search that misses
the Redis cache straight after a booking can read the replica before replay and
cache that stale answer in Redis for up to 30 seconds (`P08` TTL) — even for the
guest who just booked if she calls search with the cookie while Redis hits. Her
booking page (`GET /reservations/{id}`) is never cached, and P09's exclusion
constraint on the primary still prevents double bookings (`409 Unavailable`).

The read-your-writes promise belongs to the device holding the cookie: Maya on
another browser or device has no `hotel-wrote-at` cookie and reads the replica
like everyone else.

Five seconds is an operational bet on lag: a long burst or restarting replica
whose replay falls more than 5 seconds behind breaks read-your-writes again.

A replica that accepts a TCP connection and then hangs silently rather than
refusing is only bounded by `connectTimeout` (`1 s`) at connect time; queries on
already-open connections without a timeout could wait on a frozen host.

If the primary is lost permanently before WAL reaches the replica, bookings the
primary already confirmed (`201 Created`) but had not yet shipped are lost. A
read replica improves read scaling, not zero-data-loss durability.

## Rejected
**Every read on the primary:** Always current, and leaves the replica idle.

**Waiting for the replica before confirming (`synchronous_commit = remote_apply`):**
Eliminates stale reads, but adds commit latency (`SyncRep`) and halts every
booking whenever the replica stops — verified in Step 5 (`docs/replica-lag.md`),
where booking during a replica outage stalled until curl timed out (`000` in
`6.003310 s`) and only committed once the replica returned (`Ali` left waiting
without an answer).

**Tracking the primary WAL LSN per write cookie:** Compares the session's
write LSN against `pg_last_wal_replay_lsn()` on the replica so there is no
time window to guess. Rejected for now because it adds a replica LSN query and
token propagation on reads; worth revisiting if 5 seconds proves too short under
heavier write load or too long for primary capacity.
