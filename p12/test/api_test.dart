// The eight API tests: HTTP in, HTTP out, with the reservations in a list and the cache in a map.
// Run them with the other tests from the p9 folder:  dart test
import 'dart:async';
import 'dart:convert';

import 'package:hotel_booking/api.dart';
import 'package:hotel_booking/api_cache.dart';
import 'package:hotel_booking/api_reads.dart';
import 'package:hotel_booking/api_retry.dart';
import 'package:hotel_booking/notifications/notifications.dart';
import 'package:hotel_booking/notifications/src/email.dart';
import 'package:hotel_booking/notifications/src/queued.dart';
import 'package:hotel_booking/reservations/reservations.dart';
import 'package:hotel_booking/reservations/src/idempotency_store.dart';
import 'package:hotel_booking/reservations/src/store.dart';
import 'package:hotel_booking/rooms/rooms.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

final rooms = [Room('R7', 'Standard'), Room('R8', 'Deluxe')];
const search = '/rooms/availability?checkIn=2026-11-12&checkOut=2026-11-14';
const bothFree =
    '{"checkIn":"2026-11-12","checkOut":"2026-11-14","rooms":[{"number":"R7","type":"Standard"},{"number":"R8","type":"Deluxe"}],"next":null}';
const onlyR8 =
    '{"checkIn":"2026-11-12","checkOut":"2026-11-14","rooms":[{"number":"R8","type":"Deluxe"}],"next":null}';
const maya = {
  'guestName': 'Maya',
  'guestEmail': 'maya@example.com',
  'room': 'R7',
  'checkIn': '2026-11-12',
  'checkOut': '2026-11-14',
};
const omar = {
  'guestName': 'Omar',
  'guestEmail': 'omar@example.com',
  'room': 'R7',
  'checkIn': '2026-11-13',
  'checkOut': '2026-11-15',
};

// Redis's three commands on a map. The tests run in a second, so the 30 s TTL never ends.
class InMemoryKeyValueStore implements KeyValueStore {
  final Map<String, String> _values = {};

  @override
  Future<String?> get(String key) async => _values[key];

  @override
  Future<void> set(String key, String value, int ttlSeconds) async {
    _values[key] = value;
  }

  @override
  Future<void> increment(String key) async {
    _values[key] = '${int.parse(_values[key] ?? '0') + 1}';
  }
}

// P12: replicaIsBehind gives the app a replica that never receives a write - a replica whose
// replay is paused, as Step 3 pauses the real one. Otherwise the replica is the primary's own
// store: a replica that is never behind, which is what every test before P12 assumes. now is the
// clock.
({Handler handler, InMemoryReservationStore store}) newAppWithStore({
  Duration slowStep = Duration.zero,
  bool replicaIsBehind = false,
  DateTime Function()? now,
}) {
  final stats = Stats();
  final rows = InMemoryReservationStore();
  final store = CountingReservationStore(rows, stats);
  final service = BookingService(
    rooms,
    store,
    EmailNotificationSender(),
    slowStep: slowStep,
  );
  final replica = replicaIsBehind
      ? BookingService(
          rooms,
          CountingReservationStore(InMemoryReservationStore(), stats),
          EmailNotificationSender(),
        )
      : service;
  // One store for the whole test, as one table serves a whole run.
  final keys = InMemoryIdempotencyStore();
  // A list in memory has nothing to save at the end of a request.
  Future<Response> unitOfWork(
    FutureOr<Response> Function(BookingService service, IdempotencyStore keys)
    work,
  ) async => work(service, keys);
  // A list in memory always answers, so the database asked for is the one that answered.
  Future<ReadAnswer> reads(
    ReadFrom wanted,
    FutureOr<Response> Function(BookingService service) work,
  ) async => ReadAnswer(
    await work(wanted == ReadFrom.primary ? service : replica),
    wanted,
  );
  return (
    handler: createApi(
      rooms,
      unitOfWork,
      reads,
      ReadYourWrites(now ?? DateTime.now, const Duration(seconds: 5)),
      stats,
      AvailabilityCache(InMemoryKeyValueStore()),
    ),
    store: rows,
  );
}

Handler newApp() => newAppWithStore().handler;

Confirmation aConfirmation(int number) => Confirmation(
  'R${101 + number}',
  'guest$number@example.com',
  'R7',
  DateTime.utc(2026, 12, 1),
  DateTime.utc(2026, 12, 2),
);

Future<Response> send(
  Handler app,
  String method,
  String path, [
  Object? body,
  Map<String, String> headers = const {},
]) async => app(
  Request(
    method,
    Uri.parse('http://localhost$path'),
    body: body == null ? null : jsonEncode(body),
    headers: {'content-type': 'application/json', ...headers},
  ),
);

// A clock the test moves by hand, for the read-your-writes window: the app reads it with now, and
// the test moves it on with move.
({DateTime Function() now, void Function(Duration by) move}) testClock() {
  var time = DateTime.utc(2026, 11, 12, 9);
  return (now: () => time, move: (by) => time = time.add(by));
}

// A GET that sends back the cookie an earlier answer set, the way a browser would.
Future<Response> read(Handler app, String path, {Response? after}) {
  final cookie = after?.headers['set-cookie'];
  return send(app, 'GET', path, null, {
    if (cookie != null) 'cookie': cookie.split(';').first,
  });
}

String? answeredBy(Response response) => response.headers[readFromHeader];

// A POST carrying an Idempotency-Key header, as a retry would send it.
Future<Response> booking(Handler app, String key, Object body) =>
    send(app, 'POST', '/reservations', body, {'Idempotency-Key': key});

void main() {
  test('search answers 200 with the free rooms', () async {
    final response = await send(newApp(), 'GET', search);
    expect(response.statusCode, 200);
    expect(await response.readAsString(), bothFree);
  });

  test('booking answers 201, then 409 for a shared night', () async {
    final app = newApp();
    final first = await send(app, 'POST', '/reservations', maya);
    expect(first.statusCode, 201);
    expect(
      await first.readAsString(),
      '{"id":"R101","status":"Confirmed","notificationFailed":false}',
    );
    final second = await send(app, 'POST', '/reservations', omar);
    expect(second.statusCode, 409);
    expect(jsonDecode(await second.readAsString())['title'], 'Unavailable');
  });

  test('wrong dates answer 400 with problem details', () async {
    final response = await send(newApp(), 'POST', '/reservations', {
      ...maya,
      'checkOut': '2026-11-12',
    });
    expect(response.statusCode, 400);
    expect(response.headers['content-type'], 'application/problem+json');
    expect(
      await response.readAsString(),
      '{"title":"InvalidDates","status":400,"detail":"checkOut must be after checkIn."}',
    );
  });

  test('cancel answers 204, then 404', () async {
    final app = newApp();
    await send(app, 'POST', '/reservations', maya);
    expect((await send(app, 'DELETE', '/reservations/R101')).statusCode, 204);
    final second = await send(app, 'DELETE', '/reservations/R101');
    expect(second.statusCode, 404);
    expect(jsonDecode(await second.readAsString())['title'], 'NotFound');
  });

  test('the second search is answered by the cache', () async {
    final app = newApp();
    final first = await send(app, 'GET', search);
    final second = await send(app, 'GET', search);
    expect(await second.readAsString(), await first.readAsString());
    expect(
      await (await send(app, 'GET', '/stats')).readAsString(),
      '{"searches":2,"databaseQueries":2,"cacheHits":1,"cacheMisses":1}',
    );
  });

  test('a booking and a cancel make the next search fresh', () async {
    final app = newApp();
    expect(await (await send(app, 'GET', search)).readAsString(), bothFree);
    expect((await send(app, 'POST', '/reservations', maya)).statusCode, 201);
    expect(await (await send(app, 'GET', search)).readAsString(), onlyR8);
    expect((await send(app, 'DELETE', '/reservations/R101')).statusCode, 204);
    expect(await (await send(app, 'GET', search)).readAsString(), bothFree);
  });

  // ---------------------------------------------------------------- P09
  test(
    'two bookings at the same moment give the room one reservation',
    () async {
      // Step 1's race, as a test. Both requests pass the pre-check; only one may be saved.
      final app = newAppWithStore(slowStep: const Duration(milliseconds: 300));
      const sameStay = {
        'guestName': 'Omar',
        'guestEmail': 'omar@example.com',
        'room': 'R7',
        'checkIn': '2026-11-12',
        'checkOut': '2026-11-14',
      };

      // Started together, awaited together: Omar's check runs while Maya is still in the gap.
      final answers = await Future.wait([
        send(app.handler, 'POST', '/reservations', maya),
        send(app.handler, 'POST', '/reservations', sameStay),
      ]);

      expect(answers.map((answer) => answer.statusCode).toList()..sort(), [
        201,
        409,
      ]);
      expect(
        app.store.countConfirmed(
          rooms[0],
          DateRange(DateTime.utc(2026, 11, 12), DateTime.utc(2026, 11, 14)),
        ),
        1,
      );
    },
  );

  test('the store refuses an overlapping save even without the pre-check', () {
    // The promise the exclusion constraint keeps in PostgreSQL, kept by the list store too.
    // Nothing calls hasOverlap here: save itself must refuse.
    final store = InMemoryReservationStore();
    final stay = DateRange(
      DateTime.utc(2026, 11, 12),
      DateTime.utc(2026, 11, 14),
    );
    store.save(
      Reservation('R101', Guest('Maya', 'maya@example.com'), rooms[0], stay),
    );

    final overlapping = Reservation(
      'R102',
      Guest('Omar', 'omar@example.com'),
      rooms[0],
      DateRange(DateTime.utc(2026, 11, 13), DateTime.utc(2026, 11, 15)),
    );
    expect(() => store.save(overlapping), throwsA(isA<OverlapRejected>()));
    expect(store.countConfirmed(rooms[0], stay), 1);
  });

  // ---------------------------------------------------------------- P10
  test('a booking does not wait for a slow confirmation', () async {
    // The whole point of the queue: a one-second email must not cost the guest a second.
    final slow = EmailNotificationSender(sendSeconds: 1);
    final notifications = QueuedNotificationSender(
      slow,
      capacity: 10,
      workers: 1,
    );

    final watch = Stopwatch()..start();
    notifications.sendConfirmation(aConfirmation(1));
    watch.stop();

    expect(
      watch.elapsedMilliseconds,
      lessThan(100),
      reason: 'handing the email to the queue must be immediate',
    );
    expect(slow.sent, 0, reason: 'and the email has not been sent yet');
    expect(notifications.counts().accepted, 1);
    await notifications.close(drain: false);
  });

  test('a burst larger than the bound is refused and counted', () async {
    // Thirty confirmations into a queue of ten. The exact split depends on whether the worker got
    // a turn during the burst, which differs between runtimes, so what is asserted is what the
    // bound promises rather than a number.
    final notifications = QueuedNotificationSender(
      EmailNotificationSender(sendSeconds: 1),
      capacity: 10,
      workers: 1,
    );

    for (var number = 0; number < 30; number++) {
      notifications.sendConfirmation(aConfirmation(number));
    }

    final counts = notifications.counts();
    expect(
      counts.accepted + counts.rejected,
      30,
      reason: 'every confirmation is accounted for',
    );
    expect(
      counts.queued,
      lessThanOrEqualTo(10),
      reason: 'the queue never grows past its bound',
    );
    expect(
      counts.rejected,
      greaterThan(0),
      reason: 'and the bound really did refuse some',
    );
    // Not an equality: a worker may be part-way through sending one job, so it is neither queued
    // nor completed yet. At most one per worker can be in flight.
    final inFlight = counts.accepted - counts.completed - counts.queued;
    expect(
      inFlight,
      inInclusiveRange(0, 1),
      reason: 'at most one job per worker can be in flight',
    );
    await notifications.close(drain: false);
  });

  test('a drained shutdown finishes everything it accepted', () async {
    final slow = EmailNotificationSender(sendSeconds: 0.02);
    final notifications = QueuedNotificationSender(
      slow,
      capacity: 10,
      workers: 1,
    );
    for (var number = 0; number < 10; number++) {
      notifications.sendConfirmation(aConfirmation(number));
    }

    await notifications.close(drain: true);

    final counts = notifications.counts();
    expect(counts.accepted, 10);
    expect(counts.completed, 10);
    expect(counts.queued, 0);
    expect(slow.sent, 10);
  });

  // ---------------------------------------------------------------- P11: safe retries
  test(
    'the same key twice makes one booking and returns the same id',
    () async {
      final app = newAppWithStore();

      final first = await booking(app.handler, 'k-7f3a', maya);
      final retry = await booking(app.handler, 'k-7f3a', maya);

      expect(first.statusCode, 201);
      expect(retry.statusCode, 201);
      expect(await retry.readAsString(), await first.readAsString());
      expect(app.store.count, 1, reason: 'the retry did not book again');
    },
  );

  test('the same key with a different request answers 422', () async {
    final app = newAppWithStore();

    final first = await booking(app.handler, 'k-7f3a', maya);
    expect(first.statusCode, 201);

    final reused = await booking(app.handler, 'k-7f3a', {
      ...maya,
      'room': 'R8',
    });
    expect(reused.statusCode, 422);
    expect(reused.headers['content-type'], 'application/problem+json');
    expect(
      jsonDecode(await reused.readAsString())['title'],
      'IdempotencyKeyReused',
    );
    expect(app.store.count, 1);
  });

  test('two different keys make two bookings', () async {
    final app = newAppWithStore();

    final first = await booking(app.handler, 'k-1', maya);
    final second = await booking(app.handler, 'k-2', {...omar, 'room': 'R8'});

    expect(first.statusCode, 201);
    expect(second.statusCode, 201);
    expect(
      jsonDecode(await second.readAsString())['id'],
      isNot(jsonDecode(await first.readAsString())['id']),
    );
    expect(app.store.count, 2);
  });

  test('the retry helper stops at its deadline', () async {
    var attempts = 0;
    var slept = 0;
    var clock = 0;
    // The clock is fake too: sleeping moves it on.
    void sleep(int milliseconds) {
      slept += milliseconds;
      clock += milliseconds;
    }

    // Always fails, so only the deadline can end this. The waits are fixed at the ceiling and the
    // sleeping is counted rather than done, so the test is fast and its result is exact. The
    // attempts here take no time.
    await expectLater(
      withBackoff<String>(
        () {
          attempts++;
          throw TimeoutException('the server never answered');
        },
        1000,
        wait: (ceiling) => ceiling,
        sleep: sleep,
        now: () => clock,
      ),
      throwsA(
        isA<TimeoutException>().having(
          (failure) => failure.message,
          'message',
          'the server never answered',
        ),
      ),
    );

    expect(
      attempts,
      4,
      reason: 'waits of 100, 200, 400 fit in 1000 ms; the 800 after the fourth does not',
    );
    expect(slept, 700, reason: '100 + 200 + 400, and then it stopped');

    // Now each attempt takes 300 ms to fail. This is the case the old deadline got wrong: it
    // counted only the sleeping, so it made 4 attempts and ran to 1900 ms.
    attempts = 0;
    slept = 0;
    clock = 0;
    await expectLater(
      withBackoff<String>(
        () {
          attempts++;
          clock += 300;
          throw TimeoutException('the server never answered');
        },
        1000,
        wait: (ceiling) => ceiling,
        sleep: sleep,
        now: () => clock,
      ),
      throwsA(isA<TimeoutException>()),
    );

    expect(
      attempts,
      3,
      reason:
          'ends at 300, 700, 1200; at 1200 the 400 ms wait would pass 1000 ms',
    );
    expect(slept, 300, reason: '100 + 200, and then it stopped');
  });

  // ---------------------------------------------------------------- P12: read replica
  test('a booking can be read back', () async {
    final app = newAppWithStore();
    final booked = await send(app.handler, 'POST', '/reservations', maya);
    expect(booked.statusCode, 201);

    final found = await read(app.handler, '/reservations/R101', after: booked);
    expect(found.statusCode, 200);
    expect(
      await found.readAsString(),
      '{"id":"R101","room":"R7","checkIn":"2026-11-12","checkOut":"2026-11-14","status":"Confirmed"}',
    );

    final missing = await send(app.handler, 'GET', '/reservations/R999');
    expect(missing.statusCode, 404);
    expect(jsonDecode(await missing.readAsString())['title'], 'NotFound');
  });

  test('a guest sees her own booking while the replica is behind', () async {
    final app = newAppWithStore(replicaIsBehind: true);
    final booked = await send(app.handler, 'POST', '/reservations', maya);

    final page = await read(app.handler, '/reservations/R101', after: booked);

    expect(
      page.statusCode,
      200,
      reason: 'in Step 3 this is 404: the replica does not have it yet',
    );
    expect(answeredBy(page), 'primary');
  });

  test('someone who has not written reads the replica', () async {
    final app = newAppWithStore(replicaIsBehind: true);
    await send(app.handler, 'POST', '/reservations', maya);

    // No cookie: Omar, or Maya on her laptop. The replica answers, and it is truthfully behind.
    final page = await send(app.handler, 'GET', '/reservations/R101');

    expect(page.statusCode, 404);
    expect(answeredBy(page), 'replica');
  });

  test('her reads go back to the replica when the window ends', () async {
    final clock = testClock();
    final app = newAppWithStore(replicaIsBehind: true, now: clock.now);
    final booked = await send(app.handler, 'POST', '/reservations', maya);

    clock.move(const Duration(milliseconds: 4900));
    expect(
      answeredBy(await read(app.handler, '/reservations/R101', after: booked)),
      'primary',
    );

    clock.move(
      const Duration(milliseconds: 200),
    ); // 5.1 s after the booking: the window has ended
    expect(
      answeredBy(await read(app.handler, '/reservations/R101', after: booked)),
      'replica',
    );
  });
}
