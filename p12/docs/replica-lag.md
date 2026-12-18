# How far behind the replica runs

Measured locally on PostgreSQL 18 in Docker (`db` primary on `:5432`, `replica` on `:5433`).

| Moment | replay_lag | bytes_behind |
| --- | --- | --- |
| Nothing happening | `0.6 ms` (`00:00:00.000616`) | `0` |
| Straight after inserting 200 000 rows | `46.3 ms` (`00:00:00.046335`, old) | `25 402 160` |
| One second later | `73.4 ms` (`00:00:00.073359`) | `0` |

Three 200 000-row bursts took `73.4 ms`, `63.9 ms` (`00:00:00.06391`), and `84.7 ms` (`00:00:00.084685`) until the replica had replayed the last row (`bytes_behind = 0`).

Right after a large write, **trust `bytes_behind`** (`pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn)`), not `replay_lag`: `replay_lag` only reports how long the *last already-confirmed* WAL batch took, whereas `bytes_behind` (`25 402 160` bytes still unapplied) tells you honestly that the replica has not caught up yet.

## When the replica stops

- **Asynchronous replication (default):** Stopping `replica` did not interrupt bookings (`POST /reservations` returned `201 Created` in `0.009756 s`), and `reads` automatically caught the replica connection error and fell back to `primary` (`200 OK`, `Hotel-Read-From: primary`).
- **Synchronous `remote_apply` (`synchronous_standby_names = '*'`):** While `replica` ran, `POST /reservations` finished in `0.010111 s` and an immediate cookie-free read from `replica` returned `200 OK`; stopping `replica` stalled bookings at `COMMIT;` (`wait_event = SyncRep`) until curl timed out (`000` in `6.003310 s`, `Ali` count `0` while stopped) and the transaction finished committing (`Ali` count `1`) only once `replica` came back up.
