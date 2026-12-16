# The confirmation email, taken out of the request

## What the email was costing the guest

Sending the confirmation email synchronously inside `BookingService.reserve` with `HOTEL_EMAIL_SECONDS=1` forced every HTTP booking request to wait a full second for the mail sender even after PostgreSQL had already committed the reservation (`databaseQueries: 90`, `3` queries per booking).

```text
Sending 30 bookings, one after another...

Accepted: 30
Rejected: 0
Slowest booking: 1107 ms
Total: 30.7 s

GET /stats
{"searches":0,"databaseQueries":90,"cacheHits":0,"cacheMisses":0}
```

Every guest waited ~1.0–1.1 s for work that took only a few milliseconds, and a mail-server outage would stall every booking endpoint.

## With a queue in front of the sender

Putting `QueuedNotificationSender` (`lib/notifications/src/queued.dart`) in front of `EmailNotificationSender` (`HOTEL_EMAIL_SECONDS=1`) keeps confirmation sending off the HTTP request path. `BookingService.reserve` still awaits `notifications.sendConfirmation(...)`, which now enqueues the `Confirmation` in memory without waiting and returns immediately:

```text
POST /reservations -> 201 Created in 0.030733 s (~31 ms)
{"id":"R101","status":"Confirmed","notificationFailed":false}

Immediate GET /stats:
{"searches":0,"databaseQueries":3,"cacheHits":0,"cacheMisses":0,"notificationsAccepted":1,"notificationsRejected":0,"notificationsCompleted":0,"notificationsQueued":0}

GET /stats after 2 s:
{"searches":0,"databaseQueries":3,"cacheHits":0,"cacheMisses":0,"notificationsAccepted":1,"notificationsRejected":0,"notificationsCompleted":1,"notificationsQueued":0}
```

The single item accepted was picked up immediately by the background worker (so `queued` was `0` while `1` job was in flight during its 1 s send), and 2 s later `completed` became `1`.

## Why an unbounded queue is not the answer

Starting the app with `HOTEL_EMAIL_SECONDS=1` and `HOTEL_QUEUE_CAPACITY=10000` (effectively unbounded for a 30-booking burst) lets every booking finish fast while piling jobs into memory:

```text
Sending 30 bookings, one after another...

Accepted: 30
Rejected: 0
Slowest booking: 82 ms
Total: 0.2 s

GET /stats
{"searches":0,"databaseQueries":90,"cacheHits":0,"cacheMisses":0,"notificationsAccepted":30,"notificationsRejected":0,"notificationsCompleted":0,"notificationsQueued":29}
```

Measured counters right after the burst: `notificationsAccepted = 30`, `notificationsRejected = 0`, `notificationsQueued = 29` (`1` job already in flight on the worker).

If the burst were **30,000** bookings instead of 30, an unbounded queue would accept all 30,000 confirmation objects faster than the 1-email/second worker can drain them, holding roughly 30,000 jobs in heap RAM for over 8 hours until memory exhaustion kills the process — taking both pending bookings and queued confirmations down together.

## With a bound, and counted rejections

Starting the app with the default bound (`HOTEL_EMAIL_SECONDS=1`, `HOTEL_QUEUE_CAPACITY=10`, `HOTEL_WORKERS=1`) refuses confirmations once `_jobs.length >= 10` instead of growing RAM or blocking the booking:

```text
Sending 30 bookings, one after another...

Accepted: 30
Rejected: 0
Slowest booking: 80 ms
Total: 0.2 s

Immediate GET /stats:
{"searches":0,"databaseQueries":90,"cacheHits":0,"cacheMisses":0,"notificationsAccepted":11,"notificationsRejected":19,"notificationsCompleted":0,"notificationsQueued":10}

GET /stats after 12 s:
{"searches":0,"databaseQueries":90,"cacheHits":0,"cacheMisses":0,"notificationsAccepted":11,"notificationsRejected":19,"notificationsCompleted":11,"notificationsQueued":0}
```

All 30 room bookings succeeded (`201 Created`, slowest `80 ms`, total `0.2 s`). Immediately after the burst:
- `notificationsAccepted + notificationsRejected = 11 + 19 = 30`
- `notificationsQueued = 10` (never above `capacity = 10`, with `1` in flight)
- 12 seconds later: `notificationsAccepted = 11`, `notificationsCompleted = 11`, `notificationsQueued = 0`.

In normal steady-state running (outside a spike test), seeing `notificationsRejected > 0` tells you directly that the queue capacity, the worker count (`HOTEL_WORKERS`), or the downstream email sender is undersized for ordinary traffic.

## What stopping the app does

Sending `SIGINT` (`Ctrl+C`) invokes `notifications.close(drain: true)` in `bin/main.dart`, emptying every queued job before stopping the worker loop:

```text
Listening on http://localhost:5080
Draining the notification queue...
Notification worker stopped. accepted=11 completed=11 queued=0
```

At process exit (`status 0`), `accepted == completed` (`11 == 11`) and `queued == 0`, so a polite stop or deploy owes nobody an email. By contrast, skipping the drain (`close(drain: false)`) preserves `accepted == completed + queued` only until the process terminates, after which everything still in `queued` disappears silently from memory.

## What this design still loses

Graceful `SIGINT` draining protects polite shutdowns, but does nothing against `kill -9`, a crashed container, OOM termination, or a power cut: every confirmation currently in `_jobs` is lost immediately with no counter update and no record written anywhere. The honest durable fix is a **transactional outbox** (writing the confirmation job into PostgreSQL in the same database transaction as the reservation), which `P17` builds.
