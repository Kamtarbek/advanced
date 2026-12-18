import 'idempotency.dart';

// Keeps idempotency keys in a map, the way InMemoryReservationStore keeps reservations in a list.
// The tests use it; the real app uses PostgresIdempotencyStore.
//
// The map is the whole table here, and that is this store's version of the primary key: Dart runs
// one request's code at a time on this isolate, and there is no await between the check and the
// add in claim, so two simultaneous claims cannot both succeed.
class InMemoryIdempotencyStore implements IdempotencyStore {
  // Each key and the request hash and reservation id stored under it.
  final Map<String, ({String requestHash, String? reservationId})> _keys = {};

  @override
  KeyClaim claim(String key, String requestHash) {
    final stored = _keys[key];
    if (stored != null) {
      return KeyClaim(false, stored.requestHash, stored.reservationId);
    }
    _keys[key] = (requestHash: requestHash, reservationId: null);
    return const KeyClaim(true);
  }

  @override
  void complete(String key, String reservationId) {
    _keys[key] = (
      requestHash: _keys[key]!.requestHash,
      reservationId: reservationId,
    );
  }

  // The booking was refused, so the key must not stay: a later attempt has to be free to try
  // again. In PostgreSQL the rolled-back transaction does this; here it is explicit.
  @override
  void release(String key) {
    _keys.remove(key);
  }
}
