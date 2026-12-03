# Hotel Booking App · P03 (Dart)

Version 1 of the **PDP Advanced Software Design & Architecture (ASDA)** hotel room booking application, implemented in **Dart** following **L02** (OOP, UML, SOLID) and **P03**.

## Project Structure

```text
p3/
├── docs/
│   ├── requirements.md     # R1–R5 requirements, examples, and proof lines
│   ├── design-notes.md     # Low-level design answers, activity traces, and race notes
│   └── diagrams.drawio     # 5-page UML diagram file (open in app.diagrams.net / Draw.io)
├── analysis_options.yaml
├── bin/
│   └── hotel_booking.dart  # In-memory domain model, demo runner, and --race reproduction
└── pubspec.yaml
```

## Run Commands

```bash
# Run normal P03 demo (9-line verification output)
dart run bin/hotel_booking.dart

# Run concurrency race condition demo (two guests booking R7 simultaneously)
dart run bin/hotel_booking.dart --race

# Static analysis
dart analyze
```
