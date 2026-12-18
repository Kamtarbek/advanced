/// P12: read your own writes. After a guest books or cancels, her reads go to the primary for a
/// few seconds, because the replica may not have her change yet. Everyone else keeps reading the
/// replica.
///
/// The note lives in a cookie on the guest's side, not in this process: it comes back with her
/// next request to whichever instance answers it, and it ends with her session - open the site on
/// another device and she is a new reader, like everybody else.
library;

import 'dart:async';

import 'package:shelf/shelf.dart';

import 'reservations/reservations.dart';

// The two databases a read can go to. The primary takes every write and always has the latest
// answer; the replica copies the primary a moment later and takes the reads that may be a moment
// old. The names are what the Hotel-Read-From header says.
enum ReadFrom { replica, primary }

// What a read answered, and which database actually answered it: the wiring may send a read to the
// primary when the replica cannot be reached.
class ReadAnswer {
  ReadAnswer(this.answer, this.from);

  final Response answer;
  final ReadFrom from;
}

// Runs one read on the database it was asked for. bin/main.dart decides what the two databases are.
typedef ReadWork = Future<ReadAnswer> Function(
  ReadFrom wanted,
  FutureOr<Response> Function(BookingService service) work,
);

const cookieName = 'hotel-wrote-at';

// The latest time a cookie can name: the largest a Dart DateTime can hold. Anything larger is not a
// time this server wrote.
const _latestMs = 8640000000000000;
// Digits only, and no more of them than _latestMs has: int.tryParse would also take '+5', '-0' and
// '0x1F'.
final _wholeMs = RegExp(r'^[0-9]{1,16}$');

// The value of one cookie in the Cookie header, or null. shelf does not read cookies, and one name
// is all the router needs.
String? _cookieValue(Request request, String name) {
  for (final pair in (request.headers['cookie'] ?? '').split(';')) {
    final separator = pair.indexOf('=');
    if (separator > 0 && pair.substring(0, separator).trim() == name) {
      return pair.substring(separator + 1).trim();
    }
  }
  return null;
}

// now is the clock (bin/main.dart passes DateTime.now; a test passes its own), and window is how
// long her reads stay on the primary, in whole seconds.
class ReadYourWrites {
  ReadYourWrites(this._now, this.window);

  final DateTime Function() _now;
  final Duration window;

  // Called after a booking or a cancel has been saved on the primary. A shelf Response cannot be
  // changed, so this answers with a copy that carries the cookie.
  Response remember(Response response) => response.change(
    headers: {
      'set-cookie':
          '$cookieName=${_now().millisecondsSinceEpoch}; '
          'Max-Age=${window.inSeconds}; Path=/; SameSite=Lax; HttpOnly',
    },
  );

  // The primary while her note is younger than the window, the replica otherwise. A note this
  // server cannot read is no note: the worst a forged cookie can do is send its own reads to the
  // primary.
  ReadFrom choose(Request request) {
    final text = _cookieValue(request, cookieName);
    if (text == null ||
        !_wholeMs.hasMatch(text) ||
        int.parse(text) > _latestMs) {
      return ReadFrom.replica;
    }

    final wroteAt = DateTime.fromMillisecondsSinceEpoch(
      int.parse(text),
      isUtc: true,
    );
    final age = _now().difference(wroteAt);
    return age < window ? ReadFrom.primary : ReadFrom.replica;
  }
}
