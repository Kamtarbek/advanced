import 'package:hotel_booking/rooms/rooms.dart';

import 'booking.dart';
import 'domain.dart';

// Keeps reservations in a list. PostgresReservationStore keeps them in PostgreSQL.
class InMemoryReservationStore implements ReservationStore {
  final List<Reservation> _rows = [];

  @override
  int get count => _rows.length;

  @override
  bool hasOverlap(Room room, DateRange stay) =>
      _rows.any((row) => row.blocks(room, stay));

  // Safe here for the same reason save is: nothing else can run between the read and the use.
  @override
  String nextReservationId() => 'R${101 + _rows.length}';

  // No lock, and none is needed: Dart runs one request's code at a time on this isolate, and there
  // is no await between the check and the add, so no other request can run in the middle of this
  // method. This check is the list store's version of the exclusion constraint.
  @override
  void save(Reservation reservation) {
    if (_rows.any((row) => row.blocks(reservation.room, reservation.stay))) {
      throw OverlapRejected(
        '${reservation.room.number} already has a confirmed reservation for these nights.',
      );
    }
    _rows.add(reservation);
  }

  @override
  Reservation? find(String id) {
    for (final row in _rows) {
      if (row.id == id) return row;
    }
    return null;
  }

  @override
  int countConfirmed(Room room, DateRange stay) =>
      _rows.where((row) => row.blocks(room, stay)).length;
}
