# Hotel Booking App · P06 (Modular Monolith)

**P06** splits the hotel booking app into four bounded-context modules with explicit public contracts, internal `src/` code, automated architecture tests, **ADR-001**, and the **`Modules`** UML diagram page following **L03** and **P06**.

## Project Structure

```text
p6/
├── bin/
│   └── main.dart                       # Wiring: the only app file that names internal src/ code
├── docs/
│   ├── adr-001-modular-monolith.md     # ADR-001 decision record
│   ├── contexts.md                     # P05 bounded contexts & borders (unchanged)
│   ├── design-notes.md                 # P03, P04, and P06 sections
│   ├── diagrams.drawio                 # P03–P05 pages + "Modules"
│   ├── quality-scenarios.md            # P05 quality scenarios (unchanged)
│   └── requirements.md                 # R1–R6 (unchanged)
├── lib/
│   ├── notifications/
│   │   ├── notifications.dart          # Public contract: Confirmation, NotificationSender
│   │   └── src/
│   │       ├── email.dart
│   │       └── sms.dart
│   ├── payments/
│   │   ├── payments.dart               # Public contract: PaymentStatus, PaymentService
│   │   └── src/
│   │       └── simulated.dart
│   ├── reservations/
│   │   ├── reservations.dart           # Public contract: BookingService, BookingResult, ReservationStore, domain types
│   │   └── src/
│   │       ├── booking.dart
│   │       ├── domain.dart
│   │       └── store.dart
│   └── rooms/
│       ├── rooms.dart                  # Public contract: Room, RoomCatalog
│       └── src/
│           └── catalog.dart
├── pubspec.yaml
└── test/
    ├── architecture_test.dart          # 3 module-border checks
    └── booking_service_test.dart       # 8 booking behavior tests
```

## Verify Commands

```bash
dart test
dart run bin/main.dart
dart run bin/main.dart --race
dart analyze
```
