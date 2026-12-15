import 'package:flutter/material.dart';
import 'models.dart';
import 'repo.dart';
import 'screens/booking.dart';
import 'screens/chat.dart';
import 'screens/barber.dart';
import 'screens/admin.dart';
import 'session.dart';
import 'theme.dart';
import 'widgets.dart';

/// Push notifications to the phone's lock screen are not connected yet; in-app banners and the inbox work everywhere.
class Push {
  static void initBackground() {}
  static Future<void> register() async {}
  static Future<void> unregister() async {}
}

void showNoteBanner(Note n) {
  final m = messengerKey.currentState;
  if (m == null) return;
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    duration: const Duration(seconds: 5),
    content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(n.title, style: const TextStyle(color: C.goldLight, fontWeight: FontWeight.w700)),
      if (n.body.isNotEmpty) Text(n.body, style: const TextStyle(color: Colors.white)),
    ]),
    action: n.link.isEmpty ? null : SnackBarAction(label: 'Open', textColor: C.goldLight, onPressed: () {
      R.markNoteRead(S.uid, n.id);
      openLink(n.link);
    }),
  ));
}

void openLink(String link) {
  final nav = navKey.currentState;
  if (nav == null || link.isEmpty || S.user == null) return;
  final p = link.split('/').where((e) => e.isNotEmpty).toList();
  if (p.isEmpty) return;
  Widget? page;
  switch (p[0]) {
    case 'booking': if (p.length > 1) page = BookingDetailScreen(id: p[1]); break;
    case 'chat': if (p.length > 1) page = ChatScreen(otherId: p[1], asBarber: false); break;
    case 'bchat':
      if (p.length > 1) {
        final ids = p[1].split('__');
        page = ChatScreen(otherId: ids[0], asBarber: true, barberId: ids.length > 1 ? ids[1] : null);
      }
      break;
    case 'wallet': if (S.isPro) page = const WalletScreen(); break;
    case 'admin': if (S.isAdmin) page = const AdminScreen(); break;
  }
  if (page != null) nav.push(MaterialPageRoute(builder: (_) => page!));
}
