# Hotel Booking App · P05 (Domain & Context Boundaries)

**P05** defines the quality scenarios, ubiquitous language, bounded contexts, rule ownership, and context map following **L03** and **P05**.

> Per the P05 checklist, the Dart application and its 8 unit tests remain **unchanged** from **P04** (`P06` turns these four bounded contexts into code modules).

## Deliverables in `p5/`

- [`docs/quality-scenarios.md`](./docs/quality-scenarios.md) — Stakeholders and measurable quality scenarios `S1`–`S6`
- [`docs/contexts.md`](./docs/contexts.md) — 18 ubiquitous-language words, 4 bounded contexts (`Rooms`, `Reservations`, `Payments`, `Notifications`), same-word collisions, 8 rule owners, and 3 context borders
- [`docs/diagrams.drawio`](./docs/diagrams.drawio) — P03/P04 pages plus the new **`Context map`** page
- [`docs/requirements.md`](./docs/requirements.md) & [`docs/design-notes.md`](./docs/design-notes.md) — Unchanged from P04 (`R1`–`R6`)
- `lib/`, `bin/main.dart`, `test/booking_service_test.dart` — Unchanged P04 Dart code (8 tests pass)

## Verify Commands

```bash
dart test
dart run bin/main.dart
dart run bin/main.dart --race
dart analyze
```
