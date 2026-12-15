# ADR-004: Send confirmation emails from a bounded queue

- Status: accepted
- Date: 2026-11-14
- Supersedes: nothing. Extends ADR-003 (the booking rule in the database).

## Context

Sending the confirmation email inside the booking request made a millisecond-scale booking take a full second (`docs/queue-trace.md`). The guest waits for a mail server for no reason: the room is already theirs the moment the reservation is committed, and the email tells them something they have already been told by the 201 response.

Taking it out of the request needs somewhere to put it, and the obvious first answer - an unbounded queue - trades a slow request for an unbounded memory leak. Under a burst of bookings, an unbounded queue keeps growing in memory; a huge burst (such as 30,000 bookings) leaves thousands of jobs waiting in RAM until the process dies, taking pending bookings and emails with it.

## Decision

Send confirmations from a **bounded in-memory queue** drained by a background worker (`QueuedNotificationSender`).

- The queue holds `10` jobs by default (`HOTEL_QUEUE_CAPACITY`) and there is `1` background worker (`HOTEL_WORKERS`).
- When the queue is full a confirmation is **refused and counted**, not waited for. The booking still succeeds (`201 Created`): a confirmation is not a booking.
- Four counters are published on `GET /stats`: `notificationsAccepted`, `notificationsRejected`, `notificationsCompleted`, and `notificationsQueued`, with the invariant `accepted = completed + queued` once nothing is in flight.
- Stopping the app (`SIGINT` / `Ctrl+C`) calls `close(drain: true)` to drain the queue before the worker stops.

The concurrency model is **one bounded queue with a worker** - the simplest thing that has a limit. The alternatives below are all reasonable and all bigger.

## Alternatives considered

- **No queue: keep sending inside the request.** Simplest, and already rejected by measurement: every guest waits a full second for the mail server, and a mail-server outage turns into a booking outage.
- **An unbounded queue.** One check shorter than a bounded queue, and it has no answer to "what happens when the consumer stays slower than the producer". Memory grows until the process dies. Rejected: a queue without a limit means the machine decides the limit by crashing.
- **An actor per room.** One mailbox per room processing messages one at a time would also serialize a room's bookings. Rejected: it moves the booking rule out of the database, which ADR-003 just decided against, and it is a much larger structural change than sending an email needs.
- **A reactive pipeline.** Built-in backpressure composes well when data flows through many stages. Rejected for now: there is only one stage ("send confirmation"), and pipeline operators are heavier than one email needs.
- **Fork-join / parallel streams.** Wrong shape: fork-join splits one unit of work into independent parts and waits for all of them before returning. Sending an email is not part of the booking, and nobody waits for it.
- **Structured concurrency.** Right for work a request genuinely owns, because child tasks cannot outlive the request scope. Rejected because the whole point here is that the email must outlive the booking request.
- **Software transactional memory (STM).** Solves composing shared in-memory state updates without locks. There is no shared state to compose here; in Dart's single-isolate model, only one request runs on the isolate between awaits, and the queue itself is the only shared structure.

## Consequences

- A booking now answers in milliseconds and no longer depends on the mail server being fast or up.
- **Uncomfortable consequence 1:** Under a burst, some guests get a room (`201 Created`) and never receive a confirmation email. That loss is now a visible, counted metric (`notificationsRejected`) rather than silent request latency.
- The counters are the monitoring: any `notificationsRejected > 0` in normal traffic means the bound, worker count, or downstream sender needs adjustment.
- **Uncomfortable consequence 2:** The queue lives in memory. A clean shutdown drains it, whereas `kill -9`, a container crash, or a power cut loses everything still queued with no counter update and nothing recorded on disk.
- The booking and confirmation now succeed and fail independently, which is what makes fast bookings possible and requires an outbox later if zero lost emails is mandatory.

## When to revisit

- When losing a confirmation on process crash stops being acceptable (`P17` moves the job into PostgreSQL in the same transaction via a **transactional outbox**).
- When `notificationsRejected` is regularly above zero in normal running: either `HOTEL_QUEUE_CAPACITY`, `HOTEL_WORKERS`, or mail-server latency needs tuning.
- When a second kind of background job appears, at which point maintaining multiple hand-rolled in-memory queues becomes more expensive than adopting a durable job runner.
