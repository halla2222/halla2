import 'package:flutter_test/flutter_test.dart';
import 'package:halla2/models.dart';
import 'package:halla2/util.dart';

void main() {
  test('commission is 10% rounded to cents', () {
    expect(commissionFor(17, 0.10), 1.7);
    expect(commissionFor(23.5, 0.10), 2.35);
    expect(commissionFor(15, 0.10), 1.5);
  });

  test('money formatting', () {
    expect(money(15), '\$15');
    expect(money(1.5), '\$1.50');
    expect(money(-3.25), '-\$3.25');
  });

  test('free slots skip taken times and respect working days', () {
    final h = Hours(start: '10:00', end: '13:00', days: [0, 1, 2, 3, 4, 5, 6]);
    final now = DateTime(2026, 11, 23, 8, 0);
    final tomorrow = addDays(todayISO(now), 1);
    final s = freeSlots(hours: h, date: tomorrow, taken: [{'start': '11:00', 'end': '11:45'}], durMins: 45, now: now);
    expect(s, ['10:00', '12:00']);
    final closed = Hours(start: '10:00', end: '13:00', days: []);
    expect(freeSlots(hours: closed, date: tomorrow, taken: [], durMins: 30, now: now), isEmpty);
  });

  test('today hides slots less than 1 hour away', () {
    final h = Hours(start: '10:00', end: '14:00', days: [0, 1, 2, 3, 4, 5, 6]);
    final now = DateTime(2026, 11, 23, 11, 10);
    expect(freeSlots(hours: h, date: todayISO(now), taken: [], durMins: 30, now: now), ['12:30', '13:00', '13:30']);
  });

  test('matching prefers barbers who do the style in the area', () {
    final a = Barber(uid: 'a', name: 'A', homeVisit: true, areas: ['Hamra'], styles: ['Taper fade'],
        photos: [Photo('x', 'Taper fade')], services: [Service(name: 'Taper fade', price: 15, mins: 45)], ratingSum: 49, ratingCount: 10, replyMins: 10);
    final b = Barber(uid: 'b', name: 'B', homeVisit: true, areas: ['Jounieh'], styles: ['Buzz cut'],
        services: [Service(name: 'Buzz', price: 30, mins: 30)]);
    final r = rank([b, a], MatchPrefs(style: 'Taper fade', where: 'home', area: 'Hamra', budget: 20));
    expect(r.first.key.uid, 'a');
    expect(r.first.value, greaterThan(r.last.value));
    expect(rank([a, b], MatchPrefs(where: 'home'), blocked: {'a'}).map((e) => e.key.uid), ['b']);
  });
}
