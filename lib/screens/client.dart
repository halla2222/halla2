import 'package:flutter/material.dart';
import '../config.dart';
import '../models.dart';
import '../repo.dart';
import '../session.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'shop.dart';
import 'account.dart';
import 'booking.dart';
import 'chat.dart';

class ClientHome extends StatefulWidget {
  const ClientHome({super.key});
  @override
  State<ClientHome> createState() => _ClientHomeState();
}

class _ClientHomeState extends State<ClientHome> {
  int tab = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: tab, children: const [MatchScreen(), BookingsScreen(), ChatListScreen(), MeScreen()]),
        bottomNavigationBar: ListenableBuilder(
          listenable: S,
          builder: (_, __) => NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: [
              const NavigationDestination(icon: Icon(Icons.star_outline), selectedIcon: Icon(Icons.star, color: C.gold), label: 'Match'),
              const NavigationDestination(icon: Icon(Icons.calendar_today_outlined), selectedIcon: Icon(Icons.calendar_today, color: C.gold), label: 'Bookings'),
              const NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble, color: C.gold), label: 'Chats'),
              NavigationDestination(
                  icon: Badge(isLabelVisible: S.unread > 0, label: Text('${S.unread}'), child: const Icon(Icons.person_outline)),
                  selectedIcon: const Icon(Icons.person, color: C.gold), label: 'Me'),
            ],
          ),
        ),
      );
}

class MatchScreen extends StatefulWidget {
  const MatchScreen({super.key});
  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  MatchPrefs get p => S.prefs;

  Widget pill(String text, bool on, VoidCallback tap) => Semantics(
        button: true, selected: on, excludeSemantics: true, label: text,
        child: GestureDetector(
          onTap: tap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(color: on ? C.ink : C.card, borderRadius: BorderRadius.circular(19), border: Border.all(color: on ? C.ink : C.line2)),
            child: Text(text, style: TextStyle(color: on ? Colors.white : C.ink, fontSize: 13.5, fontWeight: FontWeight.w500)),
          ),
        ),
      );

  Widget whereOpt(String v, IconData i, String label) {
    final on = p.where == v;
    return Expanded(
      child: Semantics(
        button: true, selected: on, excludeSemantics: true, label: label,
        child: GestureDetector(
          onTap: () => setState(() => p.where = v),
          child: Container(
            height: 58, padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? C.gold : C.line2, width: on ? 2 : 1)),
            child: Row(children: [Icon(i, color: on ? C.gold : C.ink, size: 20), gap8, Text(label, style: const TextStyle(fontWeight: FontWeight.w600))]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
            Muted('Ahla ${S.name.split(' ').first}', size: 15),
            gap4,
            Text('What cut do you want?', style: serif(30)),
            gap16,
            GridView.count(
              crossAxisCount: 4, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.9,
              children: K.styles.map((s) {
                final on = p.style == s;
                return Semantics(
                  button: true, selected: on, excludeSemantics: true, label: s,
                  child: GestureDetector(
                    onTap: () => setState(() => p.style = s),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(color: on ? C.goldSoft : C.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? C.gold : C.line, width: on ? 2 : 1)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.content_cut, size: 20, color: on ? C.gold : C.muted), gap4,
                        Text(s, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, height: 1.15)),
                      ]),
                    ),
                  ),
                );
              }).toList(),
            ),
            const Lbl('Hair type'),
            Wrap(spacing: 8, runSpacing: 8, children: K.hairTypes.map((h) => pill(h, p.hair == h, () => setState(() => p.hair = h))).toList()),
            const Lbl('Where?'),
            Row(children: [whereOpt('home', Icons.home_outlined, 'At my place'), gap8, whereOpt('shop', Icons.storefront_outlined, 'At the shop')]),
            gap8,
            Row(children: [const Lbl('Budget'), const Spacer(), Text('Up to ${money(p.budget)}', style: const TextStyle(color: C.gold, fontWeight: FontWeight.w700))]),
            Slider(value: p.budget, min: 5, max: 40, divisions: 35, label: money(p.budget), onChanged: (v) => setState(() => p.budget = v)),
            const Lbl('Area'),
            DropdownButtonFormField<String>(
              initialValue: p.area, isExpanded: true,
              items: K.areas.map((a) => DropdownMenuItem(value: a, child: Text(a))).toList(),
              onChanged: (v) => setState(() => p.area = v ?? p.area),
            ),
            gap24,
            FilledButton.icon(
              onPressed: () => push(context, const ResultsScreen()),
              icon: const Icon(Icons.arrow_forward, size: 18), iconAlignment: IconAlignment.end,
              label: const Text('Find my barbers'),
            ),
          ]),
        ),
      );
}

class ResultsScreen extends StatelessWidget {
  const ResultsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = S.prefs;
    return Scaffold(
      appBar: AppBar(title: const Text('Your top matches')),
      body: FutureBuilder<List<Barber>>(
        future: R.listedBarbers(),
        builder: (context, snap) {
          if (snap.hasError) return EmptyState(Icons.wifi_off, 'Could not load barbers. Check your connection.\n${snap.error}');
          if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: C.gold));
          var list = rank(snap.data!, p, blocked: S.blocked);
          // nobody visits homes here yet → show barbers the client can go to (shops) instead of an empty page
          final widened = list.isEmpty && p.where == 'home' && snap.data!.isNotEmpty;
          if (widened) list = rank(snap.data!, p, blocked: S.blocked, anyPlace: true);
          return ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
            Wrap(spacing: 6, runSpacing: 6, children: [
              Tag(p.style), Tag(p.where == 'home' ? 'At my place' : 'At the shop'), Tag('Up to ${money(p.budget)}'), Tag(p.area),
            ]),
            gap12,
            if (widened) ...[
              Muted('No home visits in ${p.area} yet – these barbers welcome you at their shop.', size: 13),
              gap12,
            ],
            if (snap.data!.isEmpty)
              EmptyState(Icons.content_cut,
                  'Halla2 is just launching 🎉\nOur first barbers are joining this week. Check back in a few days – we\'ll have barbers in your area soon.',
                  action: OutlinedButton(onPressed: () => openUrl('https://wa.me/${S.cfg.supportWhatsApp}?text=${Uri.encodeComponent('Hi Halla2! Let me know when barbers are available in ${p.area}.')}'),
                      child: const Text('Tell me when barbers join')))
            else if (list.isEmpty)
              EmptyState(Icons.content_cut, 'No barbers match yet in this area. Try another area or "At the shop".',
                  action: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Change my search'))),
            ...list.map((e) {
              final b = e.key;
              final visits = b.homeVisit && b.areas.contains(p.area);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: CardBox(
                  label: 'Barber ${b.name}',
                  onTap: () => push(context, BarberProfileScreen(barberId: b.uid, match: e.value)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Avatar(b.name, url: b.avatarUrl), gap12,
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Flexible(child: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5), overflow: TextOverflow.ellipsis)),
                          if (b.verified) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.verified, size: 15, color: C.gold)),
                        ]),
                        Muted('${b.ratingCount > 0 ? '★ ${b.rating.toStringAsFixed(1)} (${b.ratingCount})' : 'New'} · '
                            '${[if (b.homeVisit) 'Home visits', if (b.inShop) 'at ${b.shopName}' else if (b.shop) 'Shop in ${b.area}'].join(' + ')}', size: 12.5),
                      ])),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('${e.value}%', style: serif(19, color: C.gold)),
                        const Text('match', style: TextStyle(color: C.muted, fontSize: 11)),
                      ]),
                    ]),
                    gap12,
                    if (b.photos.isNotEmpty)
                      Row(children: [
                        for (var i = 0; i < 3; i++) ...[
                          if (i > 0) const SizedBox(width: 6),
                          Expanded(child: i < b.photos.length ? PhotoTile(url: b.photos[i].url, tag: b.photos[i].tag) : const SizedBox(height: 72)),
                        ]
                      ]),
                    gap12,
                    Row(children: [
                      Text('From ${money(minPrice(b, p.style))}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      const Spacer(),
                      if (visits) Tag('Visits ${p.area}', bg: C.okBg, fg: C.ok, border: null),
                    ]),
                  ]),
                ),
              );
            }),
          ]);
        },
      ),
    );
  }
}

class BarberProfileScreen extends StatefulWidget {
  final String barberId;
  final int? match;
  final bool preview;
  const BarberProfileScreen({super.key, required this.barberId, this.match, this.preview = false});
  @override
  State<BarberProfileScreen> createState() => _BarberProfileScreenState();
}

class _BarberProfileScreenState extends State<BarberProfileScreen> {
  String tab = 'work';
  late Future<(Barber?, List<Review>)> data = load();
  Future<(Barber?, List<Review>)> load() async => (await R.getBarber(widget.barberId), await R.reviews(widget.barberId));

  Future<void> reportOrBlock(Barber b) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.flag_outlined), title: const Text('Report this barber'), onTap: () => Navigator.pop(c, 'report')),
        ListTile(leading: const Icon(Icons.block), title: const Text('Block this barber'), onTap: () => Navigator.pop(c, 'block')),
      ])),
    );
    if (!mounted || choice == null) return;
    if (choice == 'report') {
      await reportDialog(context, targetId: b.uid, kind: 'barber');
    } else if (await confirmDialog(context, 'Block ${b.name}? You won\'t see them in matches or get their messages.', ok: 'Block', danger: true)) {
      await R.block(S.uid, b.uid);
      await S.reload();
      toast('${b.name} blocked');
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<(Barber?, List<Review>)>(
        future: data,
        builder: (context, snap) {
          if (!snap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator(color: C.gold)));
          final (b, reviews) = snap.data!;
          if (b == null) return Scaffold(appBar: AppBar(), body: const EmptyState(Icons.person_off_outlined, 'Barber not found'));
          final m = widget.match ?? matchScore(b, S.prefs);
          final mine = S.user?.uid == b.uid;
          return Scaffold(
            body: CustomScrollView(slivers: [
              SliverAppBar(
                expandedHeight: 170, pinned: true, backgroundColor: C.ink, foregroundColor: Colors.white,
                actions: [if (!mine) IconButton(tooltip: 'Report or block', icon: const Icon(Icons.more_horiz), onPressed: () => reportOrBlock(b))],
                flexibleSpace: FlexibleSpaceBar(
                  background: b.coverUrl.isNotEmpty || b.photos.isNotEmpty
                      ? Image.network(b.coverUrl.isNotEmpty ? b.coverUrl : b.photos.first.url, fit: BoxFit.cover)
                      : Container(color: const Color(0xFF1C1B19)),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                sliver: SliverList.list(children: [
                  Row(children: [
                    Avatar(b.name, url: b.avatarUrl, size: 64), gap12,
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(b.name, style: serif(22)),
                      Muted(b.inShop ? 'at ${b.shopName} · ${b.area}' : '${b.homeVisit ? 'Home-visit barber' : 'Barbershop'} · ${b.area}'),
                    ])),
                  ]),
                  gap12,
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    if (b.verified) const Tag('Verified', bg: C.ink, fg: C.goldLight, border: null),
                    if (b.homeVisit) const Tag('Home service', bg: C.goldSoft, fg: Color(0xFF6B5226), border: null),
                    if (b.shop) Tag('Shop: ${b.shopAddress.isNotEmpty ? b.shopAddress : b.area}'),
                    if (b.inShop)
                      Semantics(button: true, label: 'See ${b.shopName}', child: GestureDetector(
                        onTap: () => push(context, ShopPageScreen(shopId: b.shopId)),
                        child: Tag('See all barbers at ${b.shopName} →', bg: C.goldSoft, fg: const Color(0xFF6B5226), border: null),
                      )),
                    if (b.styles.contains('Kids cut')) const Tag('Kids friendly'),
                  ]),
                  gap16,
                  CardBox(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(children: [
                      _stat(b.ratingCount > 0 ? '★ ${b.rating.toStringAsFixed(1)}' : 'New', '${b.ratingCount} reviews'),
                      _stat('$m%', 'match for you'),
                      _stat('~${b.replyMins} min', 'reply time'),
                    ]),
                  ),
                  gap12,
                  if (b.bio.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(b.bio)),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'work', label: Text('Portfolio')),
                      ButtonSegment(value: 'prices', label: Text('Prices')),
                      ButtonSegment(value: 'reviews', label: Text('Reviews')),
                    ],
                    selected: {tab},
                    onSelectionChanged: (s) => setState(() => tab = s.first),
                  ),
                  gap12,
                  if (tab == 'work')
                    b.photos.isEmpty
                        ? const Muted('No photos yet.')
                        : GridView.count(
                            crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 6, crossAxisSpacing: 6,
                            children: b.photos.map((ph) => PhotoTile(url: ph.url, tag: ph.tag, height: 104)).toList()),
                  if (tab == 'prices')
                    CardBox(padding: EdgeInsets.zero, child: Column(children: [
                      ...b.services.map((s) => ListTile(dense: true, title: Text(s.name), subtitle: Text('${s.mins} min'),
                          trailing: Text(money(s.price), style: const TextStyle(fontWeight: FontWeight.w700)))),
                      if (b.homeVisit && b.homeFee > 0)
                        ListTile(dense: true, title: const Text('Home-visit extra'), trailing: Text(money(b.homeFee))),
                    ])),
                  if (tab == 'prices' && b.homeVisit) Padding(padding: const EdgeInsets.only(top: 8), child: Muted('Visits: ${b.areas.join(', ')}')),
                  if (tab == 'reviews')
                    if (reviews.isEmpty)
                      const Muted('No reviews yet.')
                    else
                      ...reviews.map((r) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: CardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Muted('${'★' * r.rating} · ${r.clientName} · ${ago(r.at)} ago', size: 12.5),
                              if (r.text.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(r.text)),
                            ])),
                          )),
                ]),
              ),
            ]),
            bottomNavigationBar: mine || widget.preview
                ? null
                : BottomBar(child: Row(children: [
                    OutlinedButton.icon(onPressed: () => push(context, ChatScreen(otherId: b.uid, asBarber: false)),
                        icon: const Icon(Icons.chat_bubble_outline, size: 18), label: const Text('Chat')),
                    gap8,
                    Expanded(child: FilledButton(onPressed: () => push(context, BookScreen(barber: b)),
                        child: Text('Book · from ${money(minPrice(b))}'))),
                  ])),
          );
        },
      );

  Widget _stat(String a, String b) => Expanded(child: Column(children: [
        Text(a, style: serif(17)), Text(b, style: const TextStyle(color: C.muted, fontSize: 11.5)),
      ]));
}
