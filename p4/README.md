# Hotel Booking App · P04 (Dart)

Refactored version of the **P03** hotel room booking application following **L02** (SOLID, especially SRP and DIP) and **P04**.

## Project Structure

```text
p4/
├── docs/
│   ├── requirements.md       # R1–R5 from P03 + R6 (Failed message)
│   ├── design-notes.md       # P03 answers + P04 sections
│   └── diagrams.drawio       # P03 pages + "Classes - after"
├── analysis_options.yaml
├── bin/
│   └── main.dart             # Composition root: wires InMemoryReservationStore & EmailNotificationSender
├── lib/
│   ├── booking.dart          # BookingService & BookingResult (with R6)
│   ├── domain.dart           # DateRange, Guest, Room, ReservationStatus, Reservation
│   ├── hotel_booking.dart    # Library barrel exporting the 4 modules
│   ├── notifications.dart    # NotificationSender interface, EmailNotificationSender, SmsNotificationSender
│   └── stores.dart           # ReservationStore interface & InMemoryReservationStore
├── pubspec.yaml
└── test/
    └── booking_service_test.dart  # 8 tests including FakeNotificationSender, R6, and SMS
```

## Run Commands

```bash
dart test
dart run bin/main.dart
dart run bin/main.dart --race
dart analyze
```
