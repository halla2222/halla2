import 'dart:math' as math;

/// Static app settings. Money rules (commission %, membership, trial, credit limit) live in
/// Firestore `config/app` so you can change them without publishing a new app version.
class K {
  static const appName = 'Halla2';
  static const country = '+961';
  static const currency = '\$';
  static const freeCancelHours = 3;
  static const slotStepMins = 30;
  static const supportWhatsApp = '96171875628';
  static const privacyUrl = 'https://halla2-app.web.app/privacy.html';
  /// Test logins used by Apple / Google reviewers. Only these accounts can see the demo barber.
  static const reviewPhones = ['+96170000001'];
  /// app-review / test logins: no SMS, code 123456
  static const testLogins = ['+96170000001', '+96170000002', '+96170000003', '+96170000004', '+96170000005'];
  static const termsUrl = 'https://halla2-app.web.app/terms.html';
  /// Areas barbers and clients pick from. A list under `areas` in Firestore-style doc `config/app`
  /// replaces this one at start-up, so new areas can be added without an app update.
  static List<String> areas = [...defaultAreas];
  static const defaultAreas = [
    'Achrafieh', 'Hamra', 'Mar Mikhael', 'Gemmayzeh', 'Badaro', 'Verdun', 'Ras Beirut',
    'Sin el Fil', 'Dekwaneh', 'Jdeideh', 'Zalka', 'Jal el Dib', 'Antelias', 'Dbayeh',
    'Mansourieh', 'Hazmieh', 'Baabda', 'Rabieh', 'Broummana', 'Jounieh',
    // South
    'Sour', 'Al Hosh', 'Borj el Chemali', 'Ain Baal', 'Abbasiyeh', 'Maachouk', 'Bazourieh',
    'Rashidieh', 'Qlaileh', 'Burghlieh', 'Jwaya', 'Qana', 'Deir Qanoun', 'Naqoura',
    'Saida', 'Ghazieh', 'Zahrani', 'Nabatieh', 'Kfar Remman', 'Bint Jbeil', 'Tebnine', 'Marjayoun', 'Jezzine',
  ];
  static const styles = ['Taper fade', 'Skin fade', 'Classic cut', 'Buzz cut', 'Curly top', 'Beard design', 'Kids cut', 'Long hair'];
  static const hairTypes = ['Straight', 'Wavy', 'Curly', 'Thinning'];
}

/// A Halla2 plan for barbers and barber shops.
class Plan {
  final String id, name;
  final double fee, rate;
  const Plan(this.id, this.name, this.fee, this.rate);
}

class AppConfig {
  final double creditLimit, afterSplit;
  /// Plan fee for the first month (the trial month). 0 = free first month. `trialFee` in config/app.
  final double trialFee;
  final int trialDays;
  final Plan basic, pro, shopBasic, shopPro;
  final Map<String, double> travel;
  final String topUpWhish, topUpOmt, supportWhatsApp;
  const AppConfig({
    this.creditLimit = 20, this.trialDays = 30, this.afterSplit = 0.7, this.trialFee = 0.99,
    this.basic = const Plan('basic', 'Basic', 0, 0.15), this.pro = const Plan('pro', 'Pro', 19.90, 0.08),
    this.shopBasic = const Plan('basic', 'Basic', 19.90, 0.08), this.shopPro = const Plan('pro', 'Pro', 30, 0.05),
    this.travel = const {'base': 1, 'perKm': 0.5, 'min': 2, 'max': 10},
    this.topUpWhish = '', this.topUpOmt = '', this.supportWhatsApp = K.supportWhatsApp,
  });
  /// plans for independent barbers (shop = false) or barber shops (shop = true)
  Plan plan(String? id, {bool shop = false}) => shop ? (id == 'pro' ? shopPro : shopBasic) : (id == 'pro' ? pro : basic);
  /// Travel fee for a home visit, by distance (gas + the barber's time): base + per km, rounded up to $0.50,
  /// between min and max. The barber may ask more. Same formula as the server.
  double travelFee(String barberArea, String clientArea, [double barberMin = 0]) {
    var fee = ((travel['base']! + travel['perKm']! * roadKm(barberArea, clientArea)) * 2).ceil() / 2;
    fee = fee.clamp(travel['min']!, travel['max']!).toDouble();
    return fee > barberMin ? fee : barberMin;
  }
  factory AppConfig.from(Map<String, dynamic>? d) {
    d ??= {};
    double n(String k, double def) => (d![k] is num) ? (d[k] as num).toDouble() : def;
    final plans = (d['plans'] is Map && d['plans']['indie'] is Map) ? d['plans'] as Map : null;
    Plan p(String kind, String id, String name, double fee, double rate) {
      final m = plans?[kind]?[id] as Map?;
      return Plan(id, name, (m?['fee'] as num?)?.toDouble() ?? fee, (m?['rate'] as num?)?.toDouble() ?? rate);
    }
    final tr = d['travel'] is Map ? d['travel'] as Map : const {};
    double t(String k, double def) => (tr[k] as num?)?.toDouble() ?? def;
    return AppConfig(
      creditLimit: n('creditLimit', 20), trialFee: n('trialFee', 0.99), trialDays: (d['trialDays'] as num?)?.toInt() ?? 30, afterSplit: n('afterSplit', 0.7),
      basic: p('indie', 'basic', 'Basic', 0, 0.15), pro: p('indie', 'pro', 'Pro', 19.90, 0.08),
      shopBasic: p('shop', 'basic', 'Basic', 19.90, 0.08), shopPro: p('shop', 'pro', 'Pro', 30, 0.05),
      travel: {'base': t('base', 1), 'perKm': t('perKm', 0.5), 'min': t('min', 2), 'max': t('max', 10)},
      topUpWhish: d['topUpWhish'] as String? ?? '', topUpOmt: d['topUpOmt'] as String? ?? '',
      supportWhatsApp: d['supportWhatsApp'] as String? ?? K.supportWhatsApp,
    );
  }
}

/// Area centres (lat, lng) – same list as the server – for the travel-fee distance.
const areaCenters = {
  'Achrafieh': [33.8886, 35.5200], 'Hamra': [33.8963, 35.4828], 'Mar Mikhael': [33.8973, 35.5265], 'Gemmayzeh': [33.8956, 35.5156],
  'Badaro': [33.8715, 35.5160], 'Verdun': [33.8851, 35.4840], 'Ras Beirut': [33.9000, 35.4780], 'Sin el Fil': [33.8770, 35.5350],
  'Dekwaneh': [33.8800, 35.5450], 'Jdeideh': [33.8930, 35.5600], 'Zalka': [33.9050, 35.5720], 'Jal el Dib': [33.9130, 35.5800],
  'Antelias': [33.9150, 35.5900], 'Dbayeh': [33.9420, 35.5950], 'Mansourieh': [33.8600, 35.5650], 'Hazmieh': [33.8550, 35.5380],
  'Baabda': [33.8340, 35.5440], 'Rabieh': [33.9300, 35.6100], 'Broummana': [33.8820, 35.6200], 'Jounieh': [33.9800, 35.6170],
};

/// Road distance between two areas ≈ straight line × 1.3 (0 for the same area).
double roadKm(String a, String b) {
  final p = areaCenters[a], q = areaCenters[b];
  if (p == null || q == null || a == b) return 0;
  double rad(double x) => x * math.pi / 180;
  final dLat = rad(q[0] - p[0]), dLng = rad(q[1] - p[1]);
  final h = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(p[0])) * math.cos(rad(q[0])) * math.pow(math.sin(dLng / 2), 2);
  return 2 * 6371 * math.asin(math.sqrt(h)) * 1.3;
}
