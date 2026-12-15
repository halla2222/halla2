import 'package:flutter/material.dart';
import '../config.dart';
import '../models.dart';
import '../push.dart';
import '../repo.dart';
import '../session.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'admin.dart';
import 'shop.dart';

class MeScreen extends StatefulWidget {
  const MeScreen({super.key});
  @override
  State<MeScreen> createState() => _MeScreenState();
}

class _MeScreenState extends State<MeScreen> {
  final name = TextEditingController(text: S.name);
  final address = TextEditingController(text: S.profile?['address'] ?? '');

  Future<void> save() async {
    if (name.text.trim().length < 2) return toast('Enter your name');
    try {
      await R.updateUser(S.uid, {'name': name.text.trim(), 'address': address.text.trim()});
      await S.reload();
      toast('Saved');
    } catch (e) {
      toast('Could not save: ${err(e)}');
    }
  }

  Future<void> logout() async {
    await Push.unregister();
    await R.signOut();
  }

  Future<void> deleteAccount() async {
    if (!await confirmDialog(context,
        'Delete your Halla2 account? Your profile, chats access and notifications are removed. This can\'t be undone.',
        ok: 'Delete account', danger: true)) return;
    try {
      await Push.unregister();
      await R.call('deleteMyAccount');
      await R.signOut();
      toast('Your account was deleted');
    } catch (e) {
      toast('Could not delete: ${err(e)}');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: const Text('My account'), automaticallyImplyLeading: false),
          body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 32), children: [
            Row(children: [
              Avatar(S.name, size: 56), gap12,
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(S.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Muted('${S.user?.phoneNumber ?? ''} · ${S.isShop ? 'Barber shop' : S.isBarber ? 'Barber' : 'Client'}'),
              ])),
            ]),
            gap16,
            CardBox(
              label: 'Notifications',
              onTap: () => push(context, const NotificationsScreen()),
              child: Row(children: [
                const Icon(Icons.notifications_outlined), gap12, const Expanded(child: Text('Notifications', style: TextStyle(fontWeight: FontWeight.w600))),
                if (S.unread > 0) Badge(label: Text('${S.unread}')), const Icon(Icons.chevron_right),
              ]),
            ),
            gap16,
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
            if (!S.isPro) ...[
              gap12,
              TextField(controller: address, decoration: const InputDecoration(labelText: 'Home address (for home visits)')),
            ],
            gap12,
            OutlinedButton(onPressed: save, child: const Text('Save')),
            gap16,
            if (S.isLinked) ListTile(leading: const Icon(Icons.storefront_outlined), title: Text('Leave ${S.barber!.shopName}'), onTap: () async {
              if (!await confirmDialog(context, 'Leave ${S.barber!.shopName}? You\'ll stop seeing its bookings and chats.', ok: 'Leave', danger: true)) return;
              try { await R.call('unlinkBarber', {'barberId': S.barber!.uid}); await S.reload(); } catch (e) { toast('Failed: ${err(e)}'); }
            }),
            if (S.isShop) ListTile(leading: const Icon(Icons.storefront_outlined), title: const Text('Shop profile'), onTap: () => push(context, const ShopSetupScreen())),
            if (S.isAdmin) ListTile(leading: const Icon(Icons.admin_panel_settings_outlined), title: const Text('Admin'), onTap: () => push(context, const AdminScreen())),
            ListTile(leading: const Icon(Icons.support_agent), title: const Text('Contact Halla2 support'), onTap: () => openUrl('https://wa.me/${S.cfg.supportWhatsApp}')),
            ListTile(leading: const Icon(Icons.block), title: Text('Blocked (${S.blocked.length})'), onTap: () => push(context, const BlockedScreen())),
            ListTile(leading: const Icon(Icons.description_outlined), title: const Text('Terms of use'), onTap: () => openUrl(K.termsUrl)),
            ListTile(leading: const Icon(Icons.privacy_tip_outlined), title: const Text('Privacy policy'), onTap: () => openUrl(K.privacyUrl)),
            ListTile(leading: const Icon(Icons.logout), title: const Text('Log out'), onTap: logout),
            ListTile(leading: const Icon(Icons.delete_forever_outlined, color: C.no), title: const Text('Delete my account', style: TextStyle(color: C.no)), onTap: deleteAccount),
          ]),
        ),
      );
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: const Text('Notifications')),
          body: S.notes.isEmpty
              ? const EmptyState(Icons.notifications_none, 'Nothing yet. Booking updates and messages show up here.')
              : ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: S.notes.map((n) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: CardBox(
                      label: n.title,
                      color: n.read ? C.card : C.goldSoft,
                      onTap: () {
                        if (!n.read) R.markNoteRead(S.uid, n.id);
                        openLink(n.link);
                      },
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [Expanded(child: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w700))), Muted(ago(n.at), size: 12)]),
                        if (n.body.isNotEmpty) Text(n.body, style: const TextStyle(fontSize: 13.5)),
                      ]),
                    ),
                  )).toList()),
        ),
      );
}

class BlockedScreen extends StatelessWidget {
  const BlockedScreen({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: const Text('Blocked')),
          body: S.blocked.isEmpty
              ? const EmptyState(Icons.block, 'You haven\'t blocked anyone.')
              : ListView(children: S.blocked.map((id) => ListTile(
                    title: FutureBuilder<Barber?>(future: R.getBarber(id), builder: (_, s) => Text(s.data?.name ?? 'User ${id.substring(0, 6)}')),
                    trailing: TextButton(onPressed: () async { await R.unblock(S.uid, id); await S.reload(); }, child: const Text('Unblock')),
                  )).toList()),
        ),
      );
}
