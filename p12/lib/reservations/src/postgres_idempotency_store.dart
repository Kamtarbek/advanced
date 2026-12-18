import 'package:postgres/postgres.dart';

import 'idempotency.dart';

// PostgreSQL's SQLSTATE for "this row already exists". It is the signal that this is a retry.
const uniqueViolation = '23505';

// Keeps idempotency keys in PostgreSQL, on the SAME session as the reservations - one connection
// holding one transaction, which is what puts the key and the booking in one transaction.
class PostgresIdempotencyStore implements IdempotencyStore {
  // db is the session bin/main.dart opened the request's transaction on.
  PostgresIdempotencyStore(this._db);

  final Session _db;

  @override
  Future<KeyClaim> claim(String key, String requestHash) async {
    // A SAVEPOINT, so a refused INSERT rolls back only this statement. Without it the whole
    // request's transaction would be aborted, and the SELECT below could not run.
    await _db.execute('SAVEPOINT claim_key');
    try {
      await _db.execute(
        Sql.named(
          'INSERT INTO idempotency_keys (key, request_hash) VALUES (@key, @hash)',
        ),
        parameters: {'key': key, 'hash': requestHash},
      );
    } on ServerException catch (error) {
      if (error.code != uniqueViolation) {
        rethrow; // anything else is a real fault, not a retry
      }
      await _db.execute('ROLLBACK TO SAVEPOINT claim_key');
      final rows = await _db.execute(
        Sql.named(
          'SELECT request_hash, reservation_id FROM idempotency_keys WHERE key = @key',
        ),
        parameters: {'key': key},
      );
      final [storedHash, storedReservationId] = rows.first;
      return KeyClaim(
        false,
        storedHash as String,
        storedReservationId as String?,
      );
    }
    await _db.execute('RELEASE SAVEPOINT claim_key');
    return const KeyClaim(true);
  }

  @override
  Future<void> complete(String key, String reservationId) async {
    await _db.execute(
      Sql.named(
        'UPDATE idempotency_keys SET reservation_id = @id WHERE key = @key',
      ),
      parameters: {'id': reservationId, 'key': key},
    );
  }

  @override
  Future<void> release(String key) async {
    await _db.execute(
      Sql.named('DELETE FROM idempotency_keys WHERE key = @key'),
      parameters: {'key': key},
    );
  }
}
