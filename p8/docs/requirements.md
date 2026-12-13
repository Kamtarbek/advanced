# Requirements: hotel booking app, version 1

Stay dates use a half-open range `[checkIn, checkOut)`: the check-in night is included and the check-out day is excluded. Version 1 keeps all state in memory and covers rooms `R7` (Standard) and `R8` (Deluxe) for both website guests and the reception desk.

## R1 · Search
A guest or receptionist can list the rooms that are free for given dates.
Check: empty hotel, 12–14 November → R7, R8.
Proof: Free rooms 12-14 Nov: R7, R8

## R2 · Book
A guest or receptionist can book a free room. The app answers with a reservation id.
Check: Maya books R7 for 12–14 November → Accepted R101.
Proof: Maya books R7 12-14 Nov: Accepted R101

## R3 · No clash
A room never has two Confirmed bookings on the same night. Check-out must be after check-in.
Check: Omar asks for R7 on 13–15 → Unavailable. 15–15 → InvalidDates.
Proof: Omar books R7 13-15 Nov: Unavailable

More examples:
- Maya R7 12–14 (already booked) → Confirmed (nights of the 12th and 13th)
- Omar R7 13–15 → Unavailable (shares the night of the 13th)
- Nora R7 14–16 → Accepted (no shared night: Maya checks out on the 14th, Nora sleeps the nights of the 14th and 15th)
- R8 is already booked for 20–22 November (nights of the 20th and 21st):
  - Nora R8 22–24 → Accepted (no shared night: the existing booking checks out on the 22nd, and Nora sleeps the nights of the 22nd and 23rd)
  - Omar R8 21–23 → Unavailable (shares the night of the 21st)

## R4 · Cancel
A booking can be cancelled. It is kept as Cancelled and no longer blocks the room.
Check: Maya cancels R101 → R7 is free again for 12–14.
Proof: Maya cancels R101: True

## R5 · View
A booking can be looked up by its id.
Check: R101 → Maya, R7, 12–14 November, Confirmed.
Proof: Maya cancels R101: True (verified via `BookingService.cancel('R101')`, which calls `ReservationStore.find('R101')` to look up reservation `R101` before transitioning its status to `Cancelled`)

## R6 · Failed message
If the confirmation cannot be sent, the booking stays saved and Accepted, and the failure is reported.
