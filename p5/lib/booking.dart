import 'domain.dart';
import 'notifications.dart';
import 'stores.dart';

class BookingResult {
  BookingResult(
    this.outcome, [
    this.reservationId,
    this.notificationFailed = false,
  ]);

  final String outcome;
  final String? reservationId;
  final bool notificationFailed;

  @override
  String toString() =>
      reservationId == null ? outcome : '$outcome $reservationId';
}

// Depends only on the two interfaces; bin/main.dart decides which store and sender to use.
class BookingService {
  BookingService(
    this.rooms,
    this.store,
    this.notifications, {
    this.slowStep = Duration.zero,
  });

  final List<Room> rooms;
  final ReservationStore store;
  final NotificationSender notifications;
  final Duration slowStep;

  List<Room> findFreeRooms(DateRange stay) =>
      rooms.where((room) => !store.hasOverlap(room, stay)).toList();

  Future<BookingResult> reserve(Guest guest, Room room, DateRange stay) async {
    if (!stay.isValid()) return BookingResult('InvalidDates');
    if (store.hasOverlap(room, stay)) return BookingResult('Unavailable');

    // A pause that lets other requests run while this one waits.
    await Future<void>.delayed(slowStep);

    final reservation = Reservation('R${101 + store.count}', guest, room, stay);
    store.save(reservation);
    try {
      notifications.sendConfirmation(reservation);
    } catch (failure) {
      // R6: the booking is already saved, so a failed message must not undo or hide it.
      return BookingResult('Accepted', reservation.id, true);
    }
    return BookingResult('Accepted', reservation.id);
  }

  bool cancel(String reservationId) =>
      store.find(reservationId)?.cancel() ?? false;
}
