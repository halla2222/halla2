import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config.dart';
import 'models.dart';
import 'store.dart';

/// The signed-in account (phone login).
class AppUser {
  final String uid;
  final String? phoneNumber;
  const AppUser(this.uid, this.phoneNumber);
  static AppUser? of(User? u) => u == null ? null : AppUser(u.id, (u.phone ?? '').isEmpty ? null : '+${u.phone}');
}

/// All reads/writes to the backend (Supabase) in one place.
class R {
  static final db = Store();
  static AppUser? get currentUser => AppUser.of(sb.auth.currentUser);
  static int get now => DateTime.now().millisecondsSinceEpoch;
  /// which booking/chat field marks the barber side for the signed-in user: owners use ownerId, a shop barber with his own login uses barberUid
  static String proField = 'ownerId';

  // ---------- auth: phone number + 6-digit PIN ----------
  static String _email(String phone) => '${phone.replaceAll(RegExp(r'\D'), '')}@phone.halla2.app';

  /// true when this number already has an account (→ ask for the PIN), false for a new number (→ create a PIN)
  static Future<bool> phoneExists(String phone) async => (await sb.rpc('phone_status', params: {'phone': phone})) == 'exists';

  static Future<void> signInPin(String phone, String pin) async {
    try {
      await sb.auth.signInWithPassword(email: _email(phone), password: 'h2-$pin');
    } on AuthException catch (e) {
      throw e.message.toLowerCase().contains('invalid') ? 'Wrong PIN' : e.message;
    }
  }

  static Future<void> registerPin(String phone, String pin) async {
    await sb.rpc('register_phone', params: {'phone': phone, 'pin': pin});
    await signInPin(phone, pin);
  }

  static Future<void> signOut() => sb.auth.signOut();

  // ---------- users ----------
  static DocRef userRef(String uid) => db.doc('users/$uid');
  static Future<Map<String, dynamic>?> getUser(String uid) async => (await userRef(uid).get()).data();
  static Future<void> createUser(String uid, Map<String, dynamic> data) => userRef(uid).set(data);
  static Future<void> updateUser(String uid, Map<String, dynamic> data) => userRef(uid).update({...data, 'updatedAt': now});
  static Future<bool> isAdmin(String uid) async {
    try { return (await call('isAdmin')) == true; } catch (_) { return false; }
  }
  static Future<AppConfig> config() async {
    try { return AppConfig.from((await db.doc('config/app').get()).data()); } catch (_) { return const AppConfig(); }
  }

  /// Optional area list in `config/app` → `areas` (strings). Empty when not set.
  static Future<List<String>> configAreas() async {
    try {
      final a = (await db.doc('config/app').get()).data()?['areas'];
      return a is List ? a.whereType<String>().where((x) => x.trim().isNotEmpty).toList() : const [];
    } catch (_) { return const []; }
  }

  // ---------- barbers ----------
  static DocRef barberRef(String uid) => db.doc('barbers/$uid');
  static Future<Barber?> getBarber(String uid) async {
    final d = await barberRef(uid).get();
    return d.exists ? Barber.from(d) : null;
  }
  static Stream<Barber?> watchBarber(String uid) => barberRef(uid).snapshots().map((d) => d.exists ? Barber.from(d) : null);
  /// Barbers clients can book. The demo barber (for app-store reviewers) is only shown to the review test login.
  static Future<List<Barber>> listedBarbers() async {
    final reviewer = K.reviewPhones.contains(currentUser?.phoneNumber);
    return (await db.collection('barbers').where('listed', isEqualTo: true).limit(300).get()).docs
        .map(Barber.from).where((b) => !b.demo || reviewer).toList();
  }
  static Stream<List<Barber>> allBarbers() =>
      db.collection('barbers').snapshots().map((q) => q.docs.map(Barber.from).where((b) => b.status != 'deleted').toList());
  static Future<void> createBarber(Barber b) => barberRef(b.uid).set({
        ...b.editable(), 'status': 'pending', 'verified': false, 'listed': false, 'ratingSum': 0, 'ratingCount': 0,
        'createdAt': now,
      });
  static Future<void> updateBarber(Barber b) => barberRef(b.uid).update({...b.editable(), 'updatedAt': now});
  static Stream<Barber?> watchBarberDoc(String id) => watchBarber(id);

  // ---------- barber shops ----------
  static DocRef shopRef(String uid) => db.doc('shops/$uid');
  static Future<Shop?> getShop(String uid) async {
    final d = await shopRef(uid).get();
    return d.exists ? Shop.from(d) : null;
  }
  static Stream<Shop?> watchShop(String uid) => shopRef(uid).snapshots().map((d) => d.exists ? Shop.from(d) : null);
  static Future<void> createShop(Shop s) => shopRef(s.uid).set({
        ...s.editable(), 'status': 'pending', 'verified': false, 'listed': false, 'ratingSum': 0, 'ratingCount': 0, 'createdAt': now,
      });
  static Future<void> updateShop(Shop s) => shopRef(s.uid).update({...s.editable(), 'updatedAt': now});
  /// All barbers of a shop (including switched-off ones), for the owner.
  static Stream<List<Barber>> shopBarbers(String ownerId) => db.collection('barbers').where('ownerId', isEqualTo: ownerId).snapshots()
      .map((q) => q.docs.map(Barber.from).where((b) => b.status != 'deleted').toList()..sort((a, b) => a.name.compareTo(b.name)));
  /// A shop's barbers that clients can book.
  static Future<List<Barber>> shopListedBarbers(String shopId) async =>
      (await db.collection('barbers').where('shopId', isEqualTo: shopId).where('listed', isEqualTo: true).get()).docs.map(Barber.from).toList();
  static String newBarberId() => db.collection('barbers').doc().id;
  static Future<void> createShopBarber(Barber b) => barberRef(b.uid).set({
        ...b.editable(), 'ownerId': b.ownerId, 'shopId': b.shopId, 'shopName': b.shopName, 'active': b.active,
        'status': 'pending', 'verified': false, 'listed': false, 'ratingSum': 0, 'ratingCount': 0, 'createdAt': now,
      });

  static Future<String> uploadImage(String path, Uint8List bytes) async {
    final st = sb.storage.from('media');
    await st.uploadBinary(path, bytes, fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
    return st.getPublicUrl(path);
  }

  // ---------- reviews ----------
  static Future<List<Review>> reviews(String barberId) async {
    final q = await db.collection('reviews/$barberId/items').orderBy('at', descending: true).limit(50).get();
    return q.docs.map((d) => Review(d.data()!)).toList();
  }
  static Future<void> addReview(String barberId, String bookingId, Map<String, dynamic> r) =>
      db.doc('reviews/$barberId/items/$bookingId').set({...r, 'at': now});

  // ---------- bookings ----------
  static Future<List<Map>> busy(String barberId, String date) async {
    final d = await db.doc('busy/${barberId}_$date').get();
    return ((d.data()?['slots']) as List? ?? []).cast<Map>();
  }
  static Future<String> createBooking(Map<String, dynamic> data) async {
    final ref = db.collection('bookings').doc();
    await ref.set({...data, 'status': 'requested', 'reviewed': false, 'createdAt': now, 'updatedAt': now});
    return ref.id;
  }
  static Stream<Booking?> watchBooking(String id) => db.doc('bookings/$id').snapshots().map((d) => d.exists ? Booking.from(d) : null);
  static Stream<List<Booking>> bookingsFor(String uid, {required bool asBarber}) => db
      .collection('bookings')
      .where(asBarber ? proField : 'clientId', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .limit(200)
      .snapshots()
      .map((q) => q.docs.map(Booking.from).toList());
  static Future<void> updateBooking(String id, Map<String, dynamic> patch) => db.doc('bookings/$id').update({...patch, 'updatedAt': now});

  // ---------- chat ----------
  static String threadId(String clientId, String barberId) => '${clientId}__$barberId';
  static Future<ChatThread?> getThread(String tid) async {
    final d = await db.doc('chats/$tid').get();
    return d.exists ? ChatThread.from(d) : null;
  }
  static Future<void> ensureThread(String tid, Map<String, dynamic> meta) async {
    final ref = db.doc('chats/$tid');
    final d = await ref.get();
    if (!d.exists) await ref.set({'lastText': '', 'lastAt': now, 'lastFrom': '', ...meta});
  }
  static Stream<List<ChatThread>> threads(String uid, {required bool asBarber}) => db
      .collection('chats')
      .where(asBarber ? proField : 'clientId', isEqualTo: uid)
      .orderBy('lastAt', descending: true)
      .limit(100)
      .snapshots()
      .map((q) => q.docs.map(ChatThread.from).where((c) => c.lastText.isNotEmpty).toList());
  static Stream<List<Msg>> messages(String tid) =>
      db.collection('chats/$tid/messages').orderBy('at').limitToLast(300).snapshots().map((q) => q.docs.map(Msg.from).toList());
  static Future<void> sendMessage(String tid, String from, {String text = '', String imageUrl = ''}) async {
    final t = now;
    await db.collection('chats/$tid/messages').add({'from': from, 'text': text, if (imageUrl.isNotEmpty) 'imageUrl': imageUrl, 'at': t});
    await db.doc('chats/$tid').update({'lastText': text.isNotEmpty ? text : '📷 Photo', 'lastAt': t, 'lastFrom': from});
  }
  static Future<void> markThreadRead(String tid, {required bool asBarber}) =>
      db.doc('chats/$tid').update({asBarber ? 'readBarberAt' : 'readClientAt': now}).catchError((_) {});

  // ---------- wallet / notifications ----------
  static Stream<double> balance(String uid) =>
      db.doc('wallets/$uid').snapshots().map((d) => ((d.data()?['balance']) as num?)?.toDouble() ?? 0);
  static Stream<List<WalletTx>> walletTx(String uid) => db
      .collection('wallets/$uid/tx')
      .orderBy('at', descending: true)
      .limit(100)
      .snapshots()
      .map((q) => q.docs.map(WalletTx.from).toList());
  static Stream<List<Note>> notes(String uid) => db
      .collection('notifications/$uid/items')
      .orderBy('at', descending: true)
      .limit(40)
      .snapshots()
      .map((q) => q.docs.map(Note.from).toList());
  static Future<void> markNoteRead(String uid, String id) => db.doc('notifications/$uid/items/$id').update({'read': true});

  // ---------- safety ----------
  static Future<void> report({required String reporterId, required String targetId, required String kind, required String reason, String context = ''}) =>
      db.collection('reports').add({'reporterId': reporterId, 'targetId': targetId, 'kind': kind, 'reason': reason, 'context': context, 'at': now});
  static Future<List<String>> _blocked(String uid) async =>
      (((await getUser(uid))?['blocked'] as List?) ?? []).map((e) => e.toString()).toList();
  static Future<void> block(String uid, String other) async =>
      updateUser(uid, {'blocked': {...await _blocked(uid), other}.toList()});
  static Future<void> unblock(String uid, String other) async =>
      updateUser(uid, {'blocked': (await _blocked(uid))..remove(other)});

  // ---------- server functions (database) ----------
  static Future<dynamic> call(String name, [Map<String, dynamic>? data]) => sb.rpc('fn', params: {'name': name, 'p': data ?? {}});
}
