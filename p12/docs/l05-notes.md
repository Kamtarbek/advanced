# L05 notes

1. A room never has two Confirmed reservations covering the same night.
2. Write skew: both transactions read the same set, find no clash, and insert different rows — so there is no lost update for Repeatable Read to detect.
3. An exclusion constraint, because it cannot be bypassed by any code path; its cost is that it only covers rules within one table, and you still want the pre-check for a clean message.
