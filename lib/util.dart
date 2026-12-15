import 'package:intl/intl.dart';
import 'config.dart';
import 'models.dart';

String money(num n) {
  final v = (n * 100).round() / 100;
  final neg = v < 0;
  final a = v.abs();
  final s = a == a.roundToDouble() ? a.toInt().toString() : a.toStringAsFixed(2);
  return '${neg ? '-' : ''}${K.currency}$s';
}

String pad(int n) => n.toString().padLeft(2, '0');
String isoDate(DateTime d) => '${d.year}-${pad(d.month)}-${pad(d.day)}';
String todayISO([DateTime? now]) => isoDate(now ?? DateTime.now());
String addDays(String iso, int n) => isoDate(DateTime.parse('${iso}T12:00:00').add(Duration(days: n)));
int toMin(String t) {
  final p = t.split(':');
  return int.parse(p[0]) * 60 + (p.length > 1 ? int.parse(p[1]) : 0);
}
String toTime(int m) => '${pad(m ~/ 60)}:${pad(m % 60)}';
String fmtTime(String t) {
  final m = toMin(t);
  final h = m ~/ 60;
  return '${((h + 11) % 12) + 1}:${pad(m % 60)} ${h < 12 ? 'AM' : 'PM'}';
}
String fmtDay(String iso, [DateTime? now]) {
  if (iso == todayISO(now)) return 'Today';
  if (iso == addDays(todayISO(now), 1)) return 'Tomorrow';
  return DateFormat('EEE d MMM').format(DateTime.parse('${iso}T12:00:00'));
}
int dow(String iso) => DateTime.parse('${iso}T12:00:00').weekday % 7; // 0 = Sunday
int startMs(String date, String time) => DateTime.parse('${date}T$time:00').millisecondsSinceEpoch;
String ago(int ms) {
  final s = (DateTime.now().millisecondsSinceEpoch - ms) / 1000;
  if (s < 60) return 'now';
  if (s < 3600) return '${(s / 60).floor()} min';
  if (s < 86400) return '${(s / 3600).floor()} h';
  return '${(s / 86400).floor()} d';
}

const statusLabel = {
  'requested': 'Waiting for barber', 'accepted': 'Confirmed', 'on_way': 'Barber on the way', 'done': 'Completed',
  'declined': 'Declined', 'cancelled': 'Cancelled', 'expired': 'No answer',
};
const barberStatusLabel = {'requested': 'New request', 'on_way': 'On the way'};

/// Free start times for a barber on a day.
List<String> freeSlots({required Hours hours, required String date, required List<Map> taken, required int durMins, DateTime? now}) {
  final out = <String>[];
  if (!hours.days.contains(dow(date))) return out;
  final n = now ?? DateTime.now();
  final nowMin = n.hour * 60 + n.minute;
  final dur = durMins < 15 ? 15 : durMins;
  for (var t = toMin(hours.start); t + dur <= toMin(hours.end); t += K.slotStepMins) {
    if (date == todayISO(n) && t < nowMin + 60) continue;
    final clash = taken.any((s) => toMin(s['start'].toString()) < t + dur && t < toMin((s['end'] ?? s['start']).toString()));
    if (clash) continue;
    out.add(toTime(t));
  }
  return out;
}

// ---------- matching ----------
class MatchPrefs {
  String style, hair, where, area;
  double budget;
  MatchPrefs({this.style = 'Taper fade', this.hair = 'Straight', this.where = 'home', this.area = 'Achrafieh', this.budget = 20});
}

double minPrice(Barber b, [String? style]) {
  if (b.services.isEmpty) return 0;
  final key = (style ?? '').toLowerCase().split(' ').first;
  final fit = style == null ? <Service>[] : b.services.where((s) => s.name.toLowerCase().contains(key)).toList();
  final list = fit.isNotEmpty ? fit : b.services;
  return list.map((s) => s.price).reduce((a, c) => a < c ? a : c);
}

int matchScore(Barber b, MatchPrefs p) {
  double total = 0;
  final photoTags = b.photos.map((x) => x.tag).toList();
  double style = 0.3;
  if (b.styles.contains(p.style)) style = photoTags.contains(p.style) ? 1 : 0.85;
  total += 30 * style;
  double area = 0.4;
  if (p.where == 'home') area = b.areas.contains(p.area) ? 1 : 0.35;
  if (p.where == 'shop') area = b.area == p.area ? 1 : 0.55;
  total += 20 * area;
  final bayes = (b.ratingSum + 4.5 * 5) / (b.ratingCount + 5);
  total += 20 * ((bayes - 3.5) / 1.5).clamp(0, 1);
  final price = minPrice(b, p.style);
  double pf = 1;
  if (price > p.budget) pf = (1 - (price - p.budget) / p.budget).clamp(0, 1);
  total += 15 * pf;
  total += 10 * (b.hours.days.isNotEmpty ? 0.9 : 0.4);
  final r = b.replyMins;
  total += 5 * (r <= 15 ? 1 : r <= 30 ? 0.7 : 0.4);
  return total.round().clamp(0, 99);
}

List<MapEntry<Barber, int>> rank(List<Barber> all, MatchPrefs p, {Set<String> blocked = const {}, bool anyPlace = false}) {
  final l = all
      .where((b) => !blocked.contains(b.uid))
      .where((b) => anyPlace || (p.where == 'home' ? b.homeVisit : p.where == 'shop' ? b.shop : true))
      .map((b) => MapEntry(b, matchScore(b, p)))
      .toList();
  l.sort((a, b) => b.value.compareTo(a.value));
  return l;
}

double commissionFor(double total, double rate) => (total * rate * 100).round() / 100;
