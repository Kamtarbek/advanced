# L06.2 notes

- **Why a refresh right after booking can show nothing, and where the fix lives:** The read went to the replica before it finished replaying the booking from the primary; the replica answered truthfully about the rows it had, so the fix belongs in request routing — send a guest's own reads to the primary for a short window after she writes (`hotel-wrote-at` cookie).
- **Quorum math with three copies:** With `N = 3` copies, `W = 2` writes and `R = 2` reads guarantee overlap because `R + W = 4 > 3`, so the read set cannot miss the latest write; if 1 copy is down both quorums of 2 still form, whereas if 2 are down neither quorum can form.
- **What a partitioned vs connected machine chooses (CAP / PACELC):** Under a network partition a machine must choose between consistency (refusing requests) and availability (answering possibly stale data), whereas when the network is healthy (`Else`) it trades off between latency (async) and consistency (sync).
