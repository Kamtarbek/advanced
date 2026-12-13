# Quality scenarios

## Stakeholders

| Who | What they care about |
|---|---|
| Guest | Finds a free room quickly; never loses a booking |
| Receptionist | Never promises one room twice; can cancel at the desk |
| Hotel manager (domain expert) | Knows the rules; wants deposits and SMS soon |
| Development team | Can change one area without breaking the others |
| Email/SMS and payment providers | Outside systems that can be slow or down |

## S1 · Performance

| Part | S1 |
|---|---|
| Source | 200 guests |
| Stimulus | Search free rooms for 12–14 Nov |
| Environment | Within one minute |
| Artifact | Free-room search in BookingService |
| Response | Correct free rooms |
| Measure | p95 response ≤ 1 second |
| Checked in | P08 (cache), P23 (load test) |

## S2 · Data integrity

| Part | S2 |
|---|---|
| Source | 100 pairs of guests |
| Stimulus | Book the same room and nights at the same moment |
| Environment | Concurrent booking requests |
| Artifact | BookingService.reserve and the reservation store |
| Response | Exactly one Confirmed reservation per pair |
| Measure | 0 double bookings |
| Checked in | P09 |

## S3 · Availability: a failed message keeps the booking

| Part | S3 |
|---|---|
| Source | The email provider |
| Stimulus | It stops answering |
| Environment | For 10 minutes, during normal bookings |
| Artifact | BookingService.Reserve and the notification sender |
| Response | Every valid booking is still Accepted and saved; the failed message is reported |
| Measure | 0 lost bookings; every failed message is counted |
| Checked in | P04 (R6 test, done) and P10 |

## S4 · Security

| Part | S4 |
|---|---|
| Source | A guest |
| Stimulus | Tries 100 times to read another guest’s reservation |
| Environment | Normal operation |
| Artifact | Reservation lookup / Booking API |
| Response | Requests for other guests’ reservations are refused |
| Measure | 0 reservations shown to the wrong guest |
| Checked in | P21 |

## S5 · Modifiability

| Part | S5 |
|---|---|
| Source | Development team / hotel manager |
| Stimulus | The hotel adds SMS confirmations |
| Environment | During a feature update |
| Artifact | BookingService and notification sender |
| Response | BookingService is not edited; a new sender is wired |
| Measure | 0 edits to BookingService; at most 2 files change |
| Checked in | P04 (SMS sender, done) |

## S6 · Sustainability

| Part | S6 |
|---|---|
| Source | 1,000 completed searches |
| Stimulus | Running the same 1,000 searches before and after a change |
| Environment | Same workload and measurement boundary (functional unit: 1,000 completed searches) |
| Artifact | Free-room search (with P08 cache) |
| Response | Answers all 1,000 searches using less energy |
| Measure | At least 20% fewer watt-hours per 1,000 completed searches |
| Checked in | P08, P24 |
