import 'store.dart';

/// '71 234 567', '071234567', '+961 71…' → '+96171234567' (how Firebase stores phone logins). '' if not a Lebanese mobile.
String phoneKey(String raw) {
  var d = raw.replaceAll(RegExp(r'\D'), '');
  d = d.replaceFirst(RegExp(r'^961'), '').replaceFirst(RegExp(r'^0'), '');
  return d.length >= 7 && d.length <= 8 ? '+961$d' : '';
}

List<String> _strs(dynamic v) => (v as List? ?? const []).map((e) => e.toString()).toList();
double _d(dynamic v, [double def = 0]) => v is num ? v.toDouble() : def;
int _i(dynamic v, [int def = 0]) => v is num ? v.toInt() : def;

class Service {
  String name;
  double price;
  int mins;
  Service({required this.name, required this.price, required this.mins});
  factory Service.from(Map m) => Service(name: m['name']?.toString() ?? '', price: _d(m['price']), mins: _i(m['mins'], 30));
  Map<String, dynamic> toMap() => {'name': name, 'price': price, 'mins': mins};
}

class Photo {
  String url, tag;
  Photo(this.url, this.tag);
  factory Photo.from(Map m) => Photo(m['url']?.toString() ?? '', m['tag']?.toString() ?? '');
  Map<String, dynamic> toMap() => {'url': url, 'tag': tag};
}

class Hours {
  String start, end;
  List<int> days;
  Hours({this.start = '10:00', this.end = '20:00', List<int>? days}) : days = days ?? [1, 2, 3, 4, 5, 6];
  factory Hours.from(Map? m) => m == null
      ? Hours()
      : Hours(start: m['start'] ?? '10:00', end: m['end'] ?? '20:00', days: (m['days'] as List? ?? []).map((e) => _i(e)).toList());
  Map<String, dynamic> toMap() => {'start': start, 'end': end, 'days': days};
}

class Barber {
  final String uid;
  String name, bio, area, shopAddress, avatarUrl, coverUrl, status, phone, ownerId, shopId, shopName, linkedUid;
  List<String> areas, styles;
  bool homeVisit, shop, verified, listed, demo, active;
  double homeFee, ratingSum;
  int ratingCount, replyMins, trialEndsAt, nextFeeAt, dueBy;
  String plan;
  double dueRemaining;
  List<Service> services;
  List<Photo> photos;
  Hours hours;
  /// shop barbers: home visits after their shift (on/off + hours)
  bool afterOn;
  Hours after;
  double owesShop;
  Barber({
    required this.uid, this.name = '', this.bio = '', this.area = '', this.shopAddress = '', this.avatarUrl = '',
    this.coverUrl = '', this.status = 'pending', this.phone = '', String? ownerId, this.shopId = '', this.shopName = '', this.linkedUid = '', this.active = true, List<String>? areas, List<String>? styles,
    this.homeVisit = true, this.shop = false, this.verified = false, this.listed = false, this.demo = false, this.homeFee = 0,
    this.ratingSum = 0, this.ratingCount = 0, this.replyMins = 30, this.trialEndsAt = 0, this.nextFeeAt = 0, this.dueBy = 0, this.dueRemaining = 0, this.plan = 'basic',
    List<Service>? services, List<Photo>? photos, Hours? hours, this.afterOn = false, Hours? after, this.owesShop = 0,
  })  : after = after ?? Hours(start: '17:00', end: '22:00'), ownerId = ownerId ?? uid, areas = areas ?? [], styles = styles ?? [], services = services ?? [], photos = photos ?? [], hours = hours ?? Hours();

  factory Barber.from(Doc d) {
    final m = (d.data() as Map<String, dynamic>?) ?? {};
    return Barber(
      uid: d.id, name: m['name'] ?? '', bio: m['bio'] ?? '', area: m['area'] ?? '', shopAddress: m['shopAddress'] ?? '',
      avatarUrl: m['avatarUrl'] ?? '', coverUrl: m['coverUrl'] ?? '', status: m['status'] ?? 'pending', phone: m['phone'] ?? '',
      ownerId: (m['ownerId'] as String?) ?? d.id, shopId: m['shopId'] ?? '', shopName: m['shopName'] ?? '', linkedUid: m['linkedUid'] ?? '', active: m['active'] != false,
      areas: _strs(m['areas']), styles: _strs(m['styles']), homeVisit: m['homeVisit'] ?? false, shop: m['shop'] ?? false,
      verified: m['verified'] ?? false, listed: m['listed'] ?? false, demo: m['demo'] == true, homeFee: _d(m['homeFee']),
      ratingSum: _d(m['ratingSum']), ratingCount: _i(m['ratingCount']), replyMins: _i(m['replyMins'], 30),
      trialEndsAt: _i(m['trialEndsAt']), nextFeeAt: _i(m['nextFeeAt']), dueBy: _i(m['dueBy']), dueRemaining: _d(m['dueRemaining']), plan: m['plan'] ?? 'basic',
      services: (m['services'] as List? ?? []).map((e) => Service.from(e as Map)).toList(),
      photos: (m['photos'] as List? ?? []).map((e) => Photo.from(e as Map)).toList(),
      hours: Hours.from(m['hours'] as Map?),
      afterOn: (m['afterHours'] as Map?)?['on'] == true,
      after: m['afterHours'] is Map ? Hours.from(m['afterHours'] as Map) : null,
      owesShop: _d(m['owesShop']),
    );
  }

  /// Fields the barber is allowed to edit (matches firestore.rules).
  Map<String, dynamic> editable() => {
        'name': name, 'bio': bio, 'area': area, 'areas': areas, 'homeVisit': homeVisit, 'homeFee': homeFee, 'shop': shop,
        'shopAddress': shopAddress, 'styles': styles, 'services': services.map((s) => s.toMap()).toList(),
        'hours': hours.toMap(), 'photos': photos.map((p) => p.toMap()).toList(), 'avatarUrl': avatarUrl, 'coverUrl': coverUrl,
        'phone': phone, 'replyMins': replyMins,
        if (shopId.isNotEmpty) ...{'active': active, 'shopName': shopName, 'phoneKey': phoneKey(phone), 'afterHours': {...after.toMap(), 'on': afterOn}},
      };

  double get rating => ratingCount > 0 ? ratingSum / ratingCount : 0;
  String get first => name.split(' ').first;
  bool get inShop => shopId.isNotEmpty;
}

/// A barber shop: the owner manages the shop's barbers, bookings, chats and one Halla2 wallet.
class Shop {
  final String uid;
  String name, bio, area, address, phone, avatarUrl, coverUrl, status, plan;
  bool listed, verified;
  /// after-hours home visits: the barber's share of what's left after Halla2's commission (0.5–0.8)
  double afterSplit;
  List<Photo> photos;
  Hours hours;
  int trialEndsAt, nextFeeAt, dueBy;
  double dueRemaining;
  Shop({required this.uid, this.name = '', this.bio = '', this.area = '', this.address = '', this.phone = '', this.avatarUrl = '', this.coverUrl = '',
    this.status = 'pending', this.plan = 'basic', this.listed = false, this.verified = false, List<Photo>? photos, Hours? hours,
    this.trialEndsAt = 0, this.nextFeeAt = 0, this.dueBy = 0, this.dueRemaining = 0, this.afterSplit = 0.7})
      : photos = photos ?? [], hours = hours ?? Hours();
  factory Shop.from(Doc d) {
    final m = (d.data() as Map<String, dynamic>?) ?? {};
    return Shop(uid: d.id, name: m['name'] ?? '', bio: m['bio'] ?? '', area: m['area'] ?? '', address: m['address'] ?? '', phone: m['phone'] ?? '',
      avatarUrl: m['avatarUrl'] ?? '', coverUrl: m['coverUrl'] ?? '', status: m['status'] ?? 'pending', plan: m['plan'] ?? 'basic',
      listed: m['listed'] == true, verified: m['verified'] == true, photos: (m['photos'] as List? ?? []).map((e) => Photo.from(e as Map)).toList(),
      hours: Hours.from(m['hours'] as Map?), trialEndsAt: _i(m['trialEndsAt']), nextFeeAt: _i(m['nextFeeAt']), dueBy: _i(m['dueBy']), dueRemaining: _d(m['dueRemaining']), afterSplit: _d(m['afterSplit'], 0.7));
  }
  Map<String, dynamic> editable() => {'name': name, 'bio': bio, 'area': area, 'address': address, 'phone': phone, 'avatarUrl': avatarUrl, 'coverUrl': coverUrl,
        'photos': photos.map((p) => p.toMap()).toList(), 'hours': hours.toMap(), 'afterSplit': afterSplit};
}

class Booking {
  final String id;
  final Map<String, dynamic> m;
  Booking(this.id, this.m);
  factory Booking.from(Doc d) => Booking(d.id, (d.data() as Map<String, dynamic>?) ?? {});
  String get clientId => m['clientId'] ?? '';
  String get clientName => m['clientName'] ?? 'Client';
  String get clientPhone => m['clientPhone'] ?? '';
  String get barberId => m['barberId'] ?? '';
  String get barberName => m['barberName'] ?? 'Barber';
  String get barberPhone => m['barberPhone'] ?? '';
  String get ownerId => (m['ownerId'] as String?) ?? barberId;
  String get barberUid => m['barberUid'] ?? '';
  String get shopName => m['shopName'] ?? '';
  String get status => m['status'] ?? 'requested';
  String get type => m['type'] ?? 'shop';
  String get area => m['area'] ?? '';
  String get address => m['address'] ?? '';
  String get date => m['date'] ?? '';
  String get time => m['time'] ?? '';
  String get note => m['note'] ?? '';
  String get payment => m['payment'] ?? 'cash';
  int get people => _i(m['people'], 1);
  double get subtotal => _d(m['subtotal']);
  double get homeFee => _d(m['homeFee']);
  double get total => _d(m['total']);
  double get commission => _d(m['commission']);
  /// service price (commission base) – excludes the travel fee
  double get service => m['subtotal'] is num ? subtotal : total - homeFee;
  bool get afterHours => m['afterHours'] == true;
  double get barberShare => _d(m['barberShare']);
  double get shopShare => _d(m['shopShare']);
  double get owedToShop => _d(m['owedToShop']);
  double get afterSplit => _d(m['afterSplit'], 0.7);
  int get clientLateCancels => _i(m['clientLateCancels']);
  String get endTime => m['endTime'] ?? time;
  double get commissionRate => _d(m['commissionRate'], 0.10);
  bool get commissionCharged => m['commissionCharged'] == true;
  bool get reviewed => m['reviewed'] == true;
  int get startAt => _i(m['startAt']);
  int get createdAt => _i(m['createdAt']);
  List<Service> get services => (m['services'] as List? ?? []).map((e) => Service.from(e as Map)).toList();
  String get serviceNames => services.map((s) => s.name).join(' + ');
}

class ChatThread {
  final String id;
  final Map<String, dynamic> m;
  ChatThread(this.id, this.m);
  factory ChatThread.from(Doc d) => ChatThread(d.id, (d.data() as Map<String, dynamic>?) ?? {});
  String get clientId => m['clientId'] ?? '';
  String get barberId => m['barberId'] ?? '';
  String get clientName => m['clientName'] ?? 'Client';
  String get barberName => m['barberName'] ?? 'Barber';
  String get ownerId => (m['ownerId'] as String?) ?? barberId;
  String get lastText => m['lastText'] ?? '';
  String get lastFrom => m['lastFrom'] ?? '';
  int get lastAt => _i(m['lastAt']);
  int get readClientAt => _i(m['readClientAt']);
  int get readBarberAt => _i(m['readBarberAt']);
}

class Msg {
  final String id, from, text, imageUrl;
  final int at;
  Msg(this.id, this.from, this.text, this.imageUrl, this.at);
  factory Msg.from(Doc d) {
    final m = (d.data() as Map<String, dynamic>?) ?? {};
    return Msg(d.id, m['from'] ?? '', m['text'] ?? '', m['imageUrl'] ?? '', _i(m['at']));
  }
}

class Review {
  final Map<String, dynamic> m;
  Review(this.m);
  int get rating => _i(m['rating'], 5);
  String get text => m['text'] ?? '';
  String get clientName => m['clientName'] ?? '';
  int get at => _i(m['at']);
  List<String> get tags => _strs(m['tags']);
}

class WalletTx {
  final String id, type, note;
  final double amount, balanceAfter;
  final int at;
  WalletTx(this.id, this.type, this.note, this.amount, this.balanceAfter, this.at);
  factory WalletTx.from(Doc d) {
    final m = (d.data() as Map<String, dynamic>?) ?? {};
    return WalletTx(d.id, m['type'] ?? '', m['note'] ?? '', _d(m['amount']), _d(m['balanceAfter']), _i(m['at']));
  }
}

class Note {
  final String id, title, body, link, kind;
  final bool read;
  final int at;
  Note(this.id, this.title, this.body, this.link, this.kind, this.read, this.at);
  factory Note.from(Doc d) {
    final m = (d.data() as Map<String, dynamic>?) ?? {};
    return Note(d.id, m['title'] ?? '', m['body'] ?? '', m['link'] ?? '', m['kind'] ?? '', m['read'] == true, _i(m['at']));
  }
}
