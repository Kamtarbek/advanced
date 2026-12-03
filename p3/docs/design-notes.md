# P03 design notes

## Why design before code
Low-level design decides the classes of an app, what data and methods each class keeps, and who calls whom before anyone starts typing code. Following L02, putting rules in one place (such as `DateRange.overlaps()`) prevents duplicating checks across the guest website and the reception desk, keeps high cohesion and low coupling, and gives a shared diagram that is cheap to change before code is written.

## Where the methods live
- `Cancel()` (`cancel()` in Dart) belongs on `Reservation`, because `Reservation` owns the `status` attribute (`Confirmed` / `Cancelled`) and encapsulation means only `Reservation` should guard and mutate its own status transition.
- `HasOverlap()` (`hasOverlap()` in Dart) belongs on `ReservationStore`, because `ReservationStore` encapsulates the collection `_rows` of saved reservations and loops over them asking each `Reservation.blocks(room, stay)` whether it holds a `Confirmed` clash on that room and night.
- `Reservation` does not inherit from `Room` because a reservation is not a kind of room; instead, `Reservation` references `Room` (`0..* —— 1`) and owns its `DateRange` via composition (`Reservation 1 ◆—— 1 DateRange`).

## Activity traces
- **Omar, R7, 13–15 November:** Omar asks for R7 on 13–15 November, while Maya has 12–14. First diamond: is check-out after check-in? Yes. Second diamond: does a Confirmed booking share a night? Yes, the 13th. The request ends at “Unavailable · save nothing”.
- **Nora, R7, 14–16 November:** Nora asks for R7 on 14–16 November, while Maya has 12–14. First diamond: is check-out after check-in? Yes. Second diamond: does a Confirmed booking share a night? No (half-open `12–14` covers the nights of the 12th and 13th, while `14–16` covers the 14th and 15th). The request flows through “Save the reservation as Confirmed” and “Send the confirmation email” and ends at “Accepted + reservation id” (`Accepted R102`).
- **Omar, R8, 15–15 November:** Omar asks for R8 on 15–15 November. First diamond: is check-out after check-in? No (the 15th is not after the 15th). The request does not reach the second diamond and ends immediately at “InvalidDates · save nothing”.

## Prediction
- Expected line for Nora: `Nora books R7 14-16 Nov: Accepted R102` (Maya's stay ends on the 14th and does not share a night with `14–16`, and since `R101` is the first saved reservation, `store.count` is `1`, producing id `R102`).

## The race
- **Prediction:** When Maya and Omar both book R7 for 12–14 November at the same moment, R7 will end up with **2** `Confirmed` reservations (`R101` and `R102`), breaking the `R3` invariant.
- **Observation:** Both requests checked the store while it was still empty and both saved a `Confirmed` reservation for R7 on 12–14 November (`Maya: Accepted R101`, `Omar: Accepted R102`, `Confirmed reservations for R7 on 12-14 Nov: 2`). In `BookingService.reserve()`, the race window appears between the check `store.hasOverlap(room, stay)` and the write `store.save(reservation)` (widened here by `await Future<void>.delayed(slowStep)`).
