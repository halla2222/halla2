import 'dart:async';
import 'package:flutter/material.dart';
import 'config.dart';
import 'models.dart';
import 'repo.dart';
import 'util.dart';

/// Signed-in user state shared across the app.
class Session extends ChangeNotifier {
  AppUser? user;
  Map<String, dynamic>? profile;
  Barber? barber;
  Shop? shop;
  bool isAdmin = false;
  bool loading = true;
  AppConfig cfg = const AppConfig();
  MatchPrefs prefs = MatchPrefs();
  Map<String, dynamic>? draft;
  List<Note> notes = [];
  int _startedAt = 0;
  final _shown = <String>{};
  StreamSubscription? _notesSub, _barberSub;
  void Function(Note)? onNewNote;

  String get uid => user!.uid;
  String get role => profile?['role'] ?? '';
  bool get isBarber => role == 'barber';
  bool get isShop => role == 'shop';
  /// a barber who works at a shop and has his own login (sees only his bookings, chats and earnings)
  bool get isLinked => isBarber && barber != null && barber!.inShop && barber!.linkedUid == user?.uid;
  /// barber or barber shop: the business side of the app
  bool get isPro => isBarber || isShop;
  String get proName => isShop ? (shop?.name ?? name) : (barber?.name ?? name);
  String get ownerStatus => isShop ? (shop?.status ?? 'pending') : (barber?.status ?? 'pending');
  bool get ownerListed => isShop ? (shop?.listed ?? false) : (barber?.listed ?? false);
  int get trialEndsAt => isShop ? (shop?.trialEndsAt ?? 0) : (barber?.trialEndsAt ?? 0);
  int get nextFeeAt => isShop ? (shop?.nextFeeAt ?? 0) : (barber?.nextFeeAt ?? 0);
  int get dueBy => isShop ? (shop?.dueBy ?? 0) : (barber?.dueBy ?? 0);
  double get dueRemaining => isShop ? (shop?.dueRemaining ?? 0) : (barber?.dueRemaining ?? 0);
  String get plan => isShop ? (shop?.plan ?? 'basic') : (barber?.plan ?? 'basic');
  String get name => profile?['name'] ?? '';
  Set<String> get blocked => ((profile?['blocked'] as List?) ?? []).map((e) => e.toString()).toSet();
  int get unread => notes.where((n) => !n.read).length;

  Future<void> setUser(AppUser? u) async {
    user = u;
    loading = true;
    notifyListeners();
    await _notesSub?.cancel();
    await _barberSub?.cancel();
    profile = null; barber = null; shop = null; isAdmin = false; notes = []; draft = null;
    if (u != null) {
      _startedAt = DateTime.now().millisecondsSinceEpoch;
      cfg = await R.config();
      final extra = await R.configAreas();
      if (extra.isNotEmpty) K.areas = extra;
      await reload();
      _notesSub = R.notes(u.uid).listen((l) {
        notes = l;
        for (final n in l) {
          if (!n.read && n.at > _startedAt && _shown.add(n.id)) onNewNote?.call(n);
        }
        notifyListeners();
      }, onError: (_) {});
    }
    loading = false;
    notifyListeners();
  }

  Future<void> reload() async {
    if (user == null) return;
    profile = await R.getUser(uid);
    isAdmin = await R.isAdmin(uid);
    await _barberSub?.cancel();
    if (isBarber) {
      var bid = (profile?['shopBarberId'] as String?) ?? uid;
      barber = await R.getBarber(bid);
      if (barber == null && profile?['shopBarberId'] == null) {
        // maybe a shop already added him with this phone number → link him to that profile
        try {
          final r = await R.call('linkMyShop');
          if (r is Map && r['linked'] == true) {
            profile = await R.getUser(uid);
            bid = r['barberId'] as String;
            barber = await R.getBarber(bid);
          }
        } catch (_) {}
      }
      _barberSub = R.watchBarber(bid).listen((b) { barber = b; R.proField = isLinked ? 'barberUid' : 'ownerId'; notifyListeners(); }, onError: (_) {});
    } else if (isShop) {
      barber = null;
      shop = await R.getShop(uid);
      _barberSub = R.watchShop(uid).listen((s) { shop = s; notifyListeners(); }, onError: (_) {});
    } else {
      barber = null; shop = null;
    }
    R.proField = isLinked ? 'barberUid' : 'ownerId';
    final area = profile?['area'];
    if (area is String && K.areas.contains(area)) prefs.area = area;
    notifyListeners();
  }
}

final S = Session();
final navKey = GlobalKey<NavigatorState>();
