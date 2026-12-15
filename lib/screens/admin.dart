import 'package:flutter/material.dart';
import '../models.dart';
import '../repo.dart';
import '../store.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'client.dart';
import 'shop.dart';

/// Only visible to accounts listed in Firestore `admins/{uid}`.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  Future<void> topUp(BuildContext context, Barber b) => topUpOwner(context, b.ownerId, b.inShop ? b.shopName : b.name);

  Future<void> topUpOwner(BuildContext context, String ownerId, String ownerName) async {
    final amount = TextEditingController(), note = TextEditingController(text: 'Whish top-up');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Credit $ownerName'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true),
              decoration: const InputDecoration(labelText: 'Amount in \$ (negative = correction)')),
          gap8,
          TextField(controller: note, decoration: const InputDecoration(labelText: 'Note / receipt number')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Add')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final r = await R.call('adminWalletTopUp', {'ownerId': ownerId, 'amount': double.tryParse(amount.text) ?? 0, 'note': note.text.trim()});
      toast('New balance ${money((r['balance'] as num).toDouble())}');
    } catch (e) {
      toast('Failed: ${err(e)}');
    }
  }

  Future<void> setStatus(Barber b, String status) async {
    try {
      await R.call('adminSetBarberStatus', {'barberId': b.uid, 'status': status});
      toast(status == 'live' ? '${b.name} is live' : '${b.name} $status');
    } catch (e) {
      toast('Failed: ${err(e)}');
    }
  }

  Future<void> setShopStatus(Shop s, String status) async {
    try {
      await R.call('adminSetBarberStatus', {'shopId': s.uid, 'status': status});
      toast(status == 'live' ? '${s.name} is live' : '${s.name} $status');
    } catch (e) {
      toast('Failed: ${err(e)}');
    }
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Admin'),
            actions: [
              IconButton(tooltip: 'Run maintenance now', icon: const Icon(Icons.play_circle_outline), onPressed: () async {
                try {
                  final r = await R.call('adminRunMaintenance');
                  toast('Done: $r');
                } catch (e) {
                  toast('Failed: ${err(e)}');
                }
              }),
            ],
            bottom: const TabBar(labelColor: C.ink, indicatorColor: C.gold, tabs: [Tab(text: 'Barbers'), Tab(text: 'Shops'), Tab(text: 'Reports')]),
          ),
          body: TabBarView(children: [
            StreamBuilder<List<Barber>>(
              stream: R.allBarbers(),
              builder: (context, snap) {
                if (snap.hasError) return EmptyState(Icons.error_outline, '${snap.error}');
                final list = [...?snap.data]..sort((a, b) => (a.status == 'pending' ? 0 : 1).compareTo(b.status == 'pending' ? 0 : 1));
                return ListView(padding: const EdgeInsets.all(16), children: list.map((b) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: CardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Avatar(b.name, url: b.avatarUrl, size: 44), gap12,
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(b.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                            if (b.inShop) Muted('Barber at ${b.shopName} – managed in Shops', size: 12),
                            Muted('${b.area} · ${b.photos.length} photos · ${b.ratingCount} reviews · ${b.listed ? 'listed' : 'not listed'}', size: 12),
                            if (!b.inShop) StreamBuilder<double>(stream: R.balance(b.uid), builder: (_, s) => Text('Balance ${money(s.data ?? 0)}',
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: (s.data ?? 0) < 0 ? C.no : C.ok))),
                          ])),
                          StatusChip(b.status == 'live' ? 'accepted' : b.status == 'pending' ? 'requested' : 'cancelled'),
                        ]),
                        gap8,
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          OutlinedButton(onPressed: () => push(context, BarberProfileScreen(barberId: b.uid, preview: true)), child: const Text('View')),
                          if (!b.inShop && b.status != 'live') FilledButton(onPressed: () => setStatus(b, 'live'), child: const Text('Approve & verify')),
                          if (!b.inShop && b.status == 'live') OutlinedButton(onPressed: () => setStatus(b, 'suspended'), child: const Text('Suspend')),
                          if (!b.inShop) OutlinedButton(onPressed: () => topUp(context, b), child: const Text('Top up')),
                        ]),
                      ])),
                    )).toList());
              },
            ),
            StreamBuilder<QuerySnapshot>(
              stream: R.db.collection('shops').snapshots(),
              builder: (context, snap) {
                if (snap.hasError) return EmptyState(Icons.error_outline, '${snap.error}');
                final shops = (snap.data?.docs ?? []).map(Shop.from).where((s) => s.status != 'deleted').toList()
                  ..sort((a, b) => (a.status == 'pending' ? 0 : 1).compareTo(b.status == 'pending' ? 0 : 1));
                if (shops.isEmpty) return const EmptyState(Icons.storefront_outlined, 'No barber shops yet.');
                return ListView(padding: const EdgeInsets.all(16), children: shops.map((s) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: CardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Avatar(s.name, url: s.avatarUrl, size: 44), gap12,
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                            Muted('${s.area} · ${s.address} · ${s.phone}', size: 12),
                            Muted('Plan: ${s.plan == 'pro' ? 'Pro' : 'Basic'} · ${s.listed ? 'listed' : 'not listed'}', size: 12),
                            StreamBuilder<double>(stream: R.balance(s.uid), builder: (_, b) => Text('Balance ${money(b.data ?? 0)}',
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: (b.data ?? 0) < 0 ? C.no : C.ok))),
                          ])),
                          StatusChip(s.status == 'live' ? 'accepted' : s.status == 'pending' ? 'requested' : 'cancelled'),
                        ]),
                        gap8,
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          OutlinedButton(onPressed: () => push(context, ShopPageScreen(shopId: s.uid)), child: const Text('View')),
                          if (s.status != 'live') FilledButton(onPressed: () => setShopStatus(s, 'live'), child: const Text('Approve shop')),
                          if (s.status == 'live') OutlinedButton(onPressed: () => setShopStatus(s, 'suspended'), child: const Text('Suspend')),
                          OutlinedButton(onPressed: () => topUpOwner(context, s.uid, s.name), child: const Text('Top up')),
                        ]),
                      ])),
                    )).toList());
              },
            ),
            StreamBuilder<QuerySnapshot>(
              stream: R.db.collection('reports').orderBy('at', descending: true).limit(100).snapshots(),
              builder: (context, snap) {
                final docs = snap.data?.docs ?? [];
                if (docs.isEmpty) return const EmptyState(Icons.flag_outlined, 'No reports.');
                return ListView(padding: const EdgeInsets.all(16), children: docs.map((d) {
                  final m = d.data()!;
                  return Card(child: ListTile(
                    title: Text('${m['kind']} · ${m['reason']}'),
                    subtitle: Text('Target ${m['targetId']} · by ${m['reporterId']} · ${ago((m['at'] as num).toInt())} ago\n${m['context'] ?? ''}'),
                  ));
                }).toList());
              },
            ),
          ]),
        ),
      );
}
