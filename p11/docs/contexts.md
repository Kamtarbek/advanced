# Hotel contexts

## Words

| Word | Meaning here | Name in our code |
|---|---|---|
| Guest | A person staying at the hotel (name and email) | `Guest` |
| Room | A hotel room identified by its number and type | `Room (number, type)` |
| Room type | Category of room (`Standard` or `Deluxe`) | `Room (number, type)` |
| Nightly price | Price charged per night for a room type | `not in code yet` |
| Out of service | Room temporarily taken off sale and not offered to guests | `not in code yet` |
| Stay | Check-in to check-out, half-open: 12–14 Nov = the nights of the 12th and 13th | `DateRange (checkIn, checkOut)` |
| Reservation | Guest + room number + stay + status, with an id such as R101 | `Reservation (id, guest, room, stay, status)` |
| Confirmed | The room is promised to this guest for these nights | `ReservationStatus.confirmed` |
| Cancelled | The promise is withdrawn; the nights are free again | `ReservationStatus.cancelled` |
| Book | Request to reserve a room for a guest and stay | `BookingService.reserve(guest, room, stay)` |
| Cancel | Withdraw a reservation by its id | `BookingService.cancel(reservationId)` |
| Free rooms | Rooms that have no Confirmed overlap for a given stay | `BookingService.findFreeRooms(stay)` |
| Deposit | 30% upfront payment taken for a booking | `not in code yet` |
| Paid | The deposit payment succeeded | `not in code yet` |
| Declined | The deposit payment was refused | `not in code yet` |
| Confirmation message | Email or SMS telling the guest their booking is confirmed | `NotificationSender.sendConfirmation(reservation)` |
| Sent | The confirmation message was delivered | `not in code yet` |
| Failed | The confirmation message could not be delivered | `not in code yet` |

## Rooms

Job: knows which rooms the hotel sells.

| Word | Meaning here |
|---|---|
| Room | A hotel room identified by its number and type |
| Room type | Category of room (`Standard` or `Deluxe`) |
| Nightly price | Price charged per night for a room type |
| Out of service | Room temporarily taken off sale and not offered to guests |

Rules this context owns:
- A room that is out of service is not offered to guests.
- The nightly price depends on the room type (Deluxe costs more than Standard).

Needs from other contexts: nothing.
Tells other contexts: nothing (answers Reservations’ question “which rooms exist?”).

## Reservations

Job: decides whether a guest gets a room for some nights, and keeps every reservation.

| Word | Meaning here |
|---|---|
| Guest | A person staying at the hotel (name and email) |
| Stay | Check-in to check-out, half-open: 12–14 Nov = the nights of the 12th and 13th |
| Reservation | Guest + room number + stay + status, with an id such as R101 |
| Confirmed | The room is promised to this guest for these nights |
| Cancelled | The promise is withdrawn; the nights are free again |
| Book | Request to reserve a room for a guest and stay |
| Cancel | Withdraw a reservation by its id |
| Free rooms | Rooms that have no Confirmed overlap for a given stay |

Rules this context owns:
- A room never has two Confirmed reservations that share a night.
- Check-out must be after check-in.
- Cancelling a reservation frees its nights for new bookings.

Needs from other contexts: the list of rooms (Rooms), and from P17: take a deposit (Payments).
Tells other contexts: ReservationConfirmed (Notifications).

## Payments

Job: takes deposits and records whether they were paid.

| Word | Meaning here |
|---|---|
| Deposit | 30% upfront payment taken for a booking |
| Paid | The deposit payment succeeded |
| Declined | The deposit payment was refused |

Rules this context owns:
- The deposit is 30% of the stay’s price.
- Only a Paid deposit can be refunded.

Needs from other contexts: nightly price (Rooms, when calculating the 30% deposit in P17).
Tells other contexts: nothing (answers Reservations’ P17 question with `Paid` or `Declined`).

## Notifications

Job: tells guests what happened, by email or SMS.

| Word | Meaning here |
|---|---|
| Confirmation message | Email or SMS telling the guest their booking is confirmed |
| Sent | The confirmation message was delivered |
| Failed | The confirmation message could not be delivered |

Rules this context owns:
- A failed message is recorded as Failed and never changes the reservation.

Needs from other contexts: ReservationConfirmed (Reservations).
Tells other contexts: nothing.

## Same word, different meaning

| Word | Rooms | Reservations | Payments | Notifications |
|---|---|---|---|---|
| Room | R8: Deluxe, nightly price, out of service | Just the number R8 on a reservation | Not used | Text in the message: “Room R8” |
| Status | In service / out of service | Confirmed / Cancelled | Paid / Declined | Sent / Failed |
| Cancel | Take a room off sale | Withdraw a reservation | Refund a deposit | Not used |

If one shared Status field held both Confirmed and Sent/Failed, a failed SMS could overwrite Confirmed with Failed so guest Maya would lose room R7, breaking rule R6.

## Rule owners

| Card | Rule | Owner | Why this owner |
|---|---|---|---|
| 1 | A room never has two Confirmed reservations that share a night. | Reservations | It keeps every reservation of the room, so it can check them all together. |
| 2 | Check-out must be after check-in. | Reservations | The stay is its word, and it refuses wrong dates before anything else. |
| 3 | Cancelling a reservation frees its nights for new bookings. | Reservations | Only Confirmed reservations block; Cancelled ones do not. |
| 4 | A room that is out of service is not offered to guests. | Rooms | It knows which rooms are on sale. |
| 5 | The nightly price depends on the room type (Deluxe costs more than Standard). | Rooms | It keeps each room’s type and price. |
| 6 | The deposit is 30% of the stay’s price. | Payments | Money rules belong to Payments; it asks Rooms for the nightly price. |
| 7 | Only a Paid deposit can be refunded. | Payments | It keeps the payment status. |
| 8 | A failed message is recorded as Failed and never changes the reservation. | Notifications | It keeps the message status (rule R6). |

## Between contexts

### Reservations → Notifications: ReservationConfirmed (event)
- **Sent when:** a reservation is saved as Confirmed.
- **Fields:** `reservationId`, `guestEmail`, `roomNumber`, `checkIn`, `checkOut`.
- Reservations does not wait for an answer. A failed message never changes R101 (rule R6).
- **Never crosses:** Reservations’ list of reservations. Notifications never reads it.

### Reservations → Rooms: which rooms exist? (question)
- **Sent when:** Reservations searches free rooms (`findFreeRooms`) or needs the hotel’s room list.
- **What Reservations sends:** a request for the hotel’s available/existing rooms.
- **The answer and its fields:** each room’s `number` and `type` (e.g., `R7` `Standard`, `R8` `Deluxe`).
- **Never crosses:** Rooms’ nightly prices, out-of-service schedule, or internal storage; Rooms never reads Reservations’ reservations.

### Reservations → Payments: take a deposit (question, from P17)
- **Sent when:** from P17, during the booking workflow before final confirmation.
- **What Reservations sends:** `reservationId` and `amount`.
- **The answer and its fields:** `Paid` or `Declined`.
- **Never crosses:** Payments’ card details, provider keys, or payment rows; Payments never reads Reservations’ tables or decides room availability.
