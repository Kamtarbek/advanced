# Advanced Software Design & Architecture (ASDA) · Practices

PDP Level 6 (`70727U`) practice repository in **Dart**.

## Practices

- [`p3/`](./p3) — **P03:** Hotel booking domain and UML workshop (v1 in-memory Dart app, `docs/requirements.md`, `docs/design-notes.md`, `docs/diagrams.drawio`)
- [`p4/`](./p4) — **P04:** Refactor a reservation design (SOLID SRP/DIP/OCP/ISP/LSP, interfaces, R6, 8 unit tests, and `Classes - after` UML page)
- [`p5/`](./p5) — **P05:** Hotel domain and context boundaries (`docs/quality-scenarios.md`, `docs/contexts.md`, `Context map` page in `docs/diagrams.drawio`; P04 Dart code unchanged)

## Running

```bash
# P03
cd p3 && dart run bin/hotel_booking.dart

# P04
cd p4 && dart test && dart run bin/main.dart

# P05 (verify unchanged P04 code + 8 tests)
cd p5 && dart test && dart run bin/main.dart
```
