import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../config.dart';
import '../models.dart';
import '../repo.dart';
import '../session.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'account.dart';
import 'booking.dart';
import 'chat.dart';
import 'client.dart';
import 'shop.dart';

class BarberHome extends StatefulWidget {
  const BarberHome({super.key});
  @override
  State<BarberHome> createState() => _BarberHomeState();
}

class _BarberHomeState extends State<BarberHome> {
  int tab = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: tab, children: S.isShop
            ? const [BarberTodayScreen(), ShopBarbersScreen(), ChatListScreen(), WalletScreen(embedded: true), MeScreen()]
            : const [BarberTodayScreen(), ChatListScreen(), WalletScreen(embedded: true), BarberSetupScreen(), MeScreen()]),
        bottomNavigationBar: ListenableBuilder(
          listenable: S,
          builder: (_, __) => NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: [
              const NavigationDestination(icon: Icon(Icons.calendar_today_outlined), selectedIcon: Icon(Icons.calendar_today, color: C.gold), label: 'Today'),
              if (S.isShop) const NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups, color: C.gold), label: 'Barbers'),
              const NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble, color: C.gold), label: 'Chats'),
              NavigationDestination(icon: const Icon(Icons.account_balance_wallet_outlined), selectedIcon: const Icon(Icons.account_balance_wallet, color: C.gold), label: S.isLinked ? 'Earnings' : 'Wallet'),
              if (!S.isShop) const NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront, color: C.gold), label: 'Profile'),
              NavigationDestination(
                  icon: Badge(isLabelVisible: S.unread > 0, label: Text('${S.unread}'), child: const Icon(Icons.person_outline)),
                  selectedIcon: const Icon(Icons.person, color: C.gold), label: 'Me'),
            ],
          ),
        ),
      );
}

class BarberTodayScreen extends StatelessWidget {
  const BarberTodayScreen({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (context, _) {
          final b = S.barber;
          if (b == null && S.shop == null) return const Scaffold(body: Center(child: CircularProgressIndicator(color: C.gold)));
          return Scaffold(
            body: StreamBuilder<List<Booking>>(
              stream: R.bookingsFor(S.uid, asBarber: true),
              builder: (context, snap) {
                final list = snap.data ?? [];
                final today = todayISO();
                final requests = list.where((x) => x.status == 'requested').toList()..sort((a, c) => a.startAt.compareTo(c.startAt));
                final upcoming = list.where((x) => ['accepted', 'on_way'].contains(x.status)).toList()..sort((a, c) => a.startAt.compareTo(c.startAt));
                final doneToday = list.where((x) => x.status == 'done' && x.date == today);
                final kept = doneToday.fold<double>(0, (a, x) => a + x.total - (x.commissionCharged ? x.commission : commissionFor(x.service, x.commissionRate)));
                final todayCount = list.where((x) => x.date == today && ['accepted', 'on_way', 'done'].contains(x.status)).length;
                return ListView(padding: EdgeInsets.zero, children: [
                  Container(
                    color: C.ink,
                    padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 20, 20, 20),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(DateFormat('EEEE d MMMM').format(DateTime.now()), style: const TextStyle(color: Color(0xFFCBBFA9))),
                      gap4,
                      Text(S.isShop ? S.shop!.name : 'Sabah el kheir, ${b!.first}', style: serif(25, w: FontWeight.w600, color: Colors.white)),
                      gap16,
                      Row(children: [
                        _heroStat(money(kept), 'kept today'), gap8,
                        _heroStat('$todayCount', 'bookings today'), gap8,
                        S.isShop ? _heroStat('${upcoming.length}', 'coming up') : _heroStat(b!.ratingCount > 0 ? '★ ${b.rating.toStringAsFixed(1)}' : 'New', 'rating'),
                      ]),
                    ]),
                  ),
                  if (S.ownerStatus == 'pending') _note(Icons.verified_user_outlined, S.isShop ? 'Your shop is being reviewed. Add your barbers now – clients will see them once Halla2 verifies the shop (usually within 24h).' : 'Your profile is being reviewed. Clients will see you once Halla2 verifies it (usually within 24h).'),
                  if (S.ownerStatus == 'suspended') _note(Icons.pause_circle_outline, 'Your profile is paused. Contact Halla2 support.'),
                  if (S.ownerStatus == 'live' && !S.ownerListed)
                    _note(Icons.account_balance_wallet_outlined, 'You\'re hidden from new clients until you pay your Halla2 balance. Open Wallet to see how.',
                        onTap: () => push(context, const WalletScreen())),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (snap.hasError) Muted('Could not load bookings: ${snap.error}'),
                      if (requests.isNotEmpty) ...[Lbl('New requests (${requests.length})'), ...requests.map((x) => BookingRow(x, forBarber: true))],
                      const Lbl('Coming up'),
                      if (upcoming.isEmpty) const Muted('Nothing booked yet. New requests appear here instantly.'),
                      ...upcoming.map((x) => BookingRow(x, forBarber: true)),
                      gap8,
                      OutlinedButton.icon(onPressed: () => push(context, S.isShop ? ShopPageScreen(shopId: S.uid) : BarberProfileScreen(barberId: S.barber?.uid ?? S.uid, preview: true)),
                          icon: const Icon(Icons.visibility_outlined, size: 18), label: Text(S.isShop ? 'See my shop as clients see it' : 'See my profile as clients see it')),
                    ]),
                  ),
                ]);
              },
            ),
          );
        },
      );

  Widget _heroStat(String a, String b) => Expanded(child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(color: C.dark2, borderRadius: BorderRadius.circular(14)),
        child: Column(children: [
          Text(a, style: serif(17, color: Colors.white)), Text(b, style: const TextStyle(color: Color(0xFFCBBFA9), fontSize: 11.5)),
        ]),
      ));

  Widget _note(IconData i, String t, {VoidCallback? onTap}) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: CardBox(color: C.goldSoft, border: null, onTap: onTap, label: t,
            child: Row(children: [Icon(i, size: 18, color: const Color(0xFF6B5226)), gap8, Expanded(child: Text(t, style: const TextStyle(fontSize: 13)))])),
      );
}

// ---------------- wallet & earnings ----------------
class WalletScreen extends StatefulWidget {
  final bool embedded;
  const WalletScreen({super.key, this.embedded = false});
  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  String period = 'week';

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: S, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final cfg = S.cfg;
    final plan = cfg.plan(S.plan, shop: S.isShop);
    final ratePct = (plan.rate * 100).round();
    final now = R.now;
    final inTrial = S.trialEndsAt > now;
    final df = DateFormat('d MMM yyyy');
    return Scaffold(
      appBar: AppBar(title: Text(S.isLinked ? 'My earnings' : 'Wallet & earnings'), automaticallyImplyLeading: !widget.embedded),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
        if (S.isLinked) Muted('${S.barber!.shopName} pays Halla2 for the shop – here are your own cuts.', size: 13),
        if (S.isLinked && S.barber!.owesShop > 0.009) ...[
          gap8,
          CardBox(color: C.goldSoft, border: null, child: Text('From after-hours visits you owe ${S.barber!.shopName} ${money(S.barber!.owesShop)}. Settle it with the owner – he marks it as paid.', style: const TextStyle(fontSize: 13.5))),
        ],
        if (!S.isLinked) StreamBuilder<double>(
          stream: R.balance(S.uid),
          builder: (context, snap) {
            final bal = snap.data ?? 0;
            final due = S.dueRemaining;
            final overdue = due > 0.009 && now > S.dueBy;
            final hidden = bal < -cfg.creditLimit || overdue;
            return CardBox(
              color: C.ink, border: null, padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Halla2 balance', style: TextStyle(color: Color(0xFFCBBFA9))),
                gap4,
                Text(money(bal), style: serif(36, color: bal < 0 ? const Color(0xFFF0B9A8) : Colors.white)),
                gap8,
                if (due > 0.009) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: overdue ? const Color(0xFF5A1F14) : C.dark2, borderRadius: BorderRadius.circular(10)),
                    child: Text(overdue
                        ? 'Overdue: ${money(due)} was due by ${DateFormat('EEE d MMM').format(DateTime.fromMillisecondsSinceEpoch(S.dueBy - 60000))}'
                        : 'Weekly payment: ${money(due)} due by ${DateFormat('EEE d MMM').format(DateTime.fromMillisecondsSinceEpoch(S.dueBy - 60000))}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                ],
                Text(hidden
                    ? (overdue ? 'Hidden from new clients until the weekly payment is received.' : 'Hidden from new clients – you owe more than ${money(cfg.creditLimit)}. Pay to appear again.')
                    : bal < 0 ? 'You owe Halla2 ${money(-bal)}. You stay visible until you owe ${money(cfg.creditLimit)}.' : 'You\'re in good standing.',
                    style: const TextStyle(color: C.goldLight, fontSize: 13)),
              ]),
            );
          },
        ),
        if (!S.isLinked) ...[
        gap12,
        CardBox(border: C.gold, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('How Halla2 charges', style: TextStyle(fontWeight: FontWeight.w700)),
          gap8,
          if (inTrial) Text('• Your first month: ${cfg.trialFee > 0 ? 'only ${money(cfg.trialFee)}' : 'free'} – no plan fee and no commission until ${df.format(DateTime.fromMillisecondsSinceEpoch(S.trialEndsAt))}.', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
          Text('• Your plan: ${plan.name} – ${plan.fee > 0 ? '${money(plan.fee)}/month + ' : 'no monthly fee, '}$ratePct% of the service price of every completed booking (hair, beard, everything), deducted automatically from this balance.', style: const TextStyle(fontSize: 13.5)),
          const Text('• Travel fees for home visits are 100% yours – Halla2 never takes commission on them.', style: TextStyle(fontSize: 13.5)),
          if (!inTrial && S.nextFeeAt > 0) Text('• Next plan fee on ${df.format(DateTime.fromMillisecondsSinceEpoch(S.nextFeeAt))}.', style: const TextStyle(fontSize: 13.5)),
          const Text('• Clients pay you directly (cash or Whish). You keep the rest.', style: TextStyle(fontSize: 13.5)),
          Text('• Every Sunday your balance for the past week is fixed. Pay it by Wednesday night. You can owe up to ${money(cfg.creditLimit)} at any time.', style: const TextStyle(fontSize: 13.5)),
          gap12,
          const Text('Top up', style: TextStyle(fontWeight: FontWeight.w700)),
          gap4,
          Text(cfg.topUpWhish.isNotEmpty || cfg.topUpOmt.isNotEmpty
              ? 'Send to ${[if (cfg.topUpWhish.isNotEmpty) 'Whish ${cfg.topUpWhish}', if (cfg.topUpOmt.isNotEmpty) 'OMT ${cfg.topUpOmt}'].join(' or ')}, then send us the receipt. We add it to your balance within a few hours.'
              : 'Send the amount by Whish or OMT to Halla2, then send us the receipt. We add it to your balance within a few hours.',
              style: const TextStyle(fontSize: 13.5)),
          gap8,
          OutlinedButton.icon(
            onPressed: () => openUrl('https://wa.me/${cfg.supportWhatsApp}?text=${Uri.encodeComponent('Hi Halla2, I sent a top-up for my ${S.isShop ? 'shop' : 'barber'} account (${S.proName}). Receipt attached.')}'),
            icon: const Icon(Icons.receipt_long_outlined, size: 18), label: const Text('Send receipt on WhatsApp'),
          ),
        ])),
        gap12,
        _PlanPicker(current: S.plan),
        ],
        gap16,
        Row(children: [
          const Lbl('Earnings'), const Spacer(),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [ButtonSegment(value: 'week', label: Text('Week')), ButtonSegment(value: 'month', label: Text('Month'))],
            selected: {period}, onSelectionChanged: (s) => setState(() => period = s.first),
          ),
        ]),
        StreamBuilder<List<Booking>>(
          stream: R.bookingsFor(S.uid, asBarber: true),
          builder: (context, snap) {
            final days = period == 'week' ? 7 : 30;
            final from = addDays(todayISO(), -(days - 1));
            final done = (snap.data ?? []).where((x) => x.status == 'done' && x.date.compareTo(from) >= 0).toList();
            final gross = done.fold<double>(0, (a, x) => a + x.total);
            final comm = done.fold<double>(0, (a, x) => a + (x.commissionCharged ? x.commission : commissionFor(x.service, x.commissionRate)));
            final cash = done.where((x) => x.payment != 'whish').fold<double>(0, (a, x) => a + x.total);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              CardBox(child: Column(children: [
                Row2('${done.length} completed cut${done.length == 1 ? '' : 's'}', money(gross), bold: true),
                Row2('Cash', money(cash), muted: true),
                Row2('Whish', money(gross - cash), muted: true),
                Row2('Halla2 $ratePct%', '-${money(comm)}', muted: true),
                const Divider(color: C.line),
                Row2('You keep', money(gross - comm), bold: true),
              ])),
              if (S.isShop && done.isNotEmpty) ...[
                gap12,
                const Lbl('Per barber'),
                CardBox(child: Column(children: [
                  for (final e in (() {
                    final m = <String, List<Booking>>{};
                    for (final x in done) { m.putIfAbsent(x.barberName, () => []).add(x); }
                    return m.entries.toList()..sort((a, b) => b.value.length.compareTo(a.value.length));
                  })())
                    Row2('${e.key} · ${e.value.length} cut${e.value.length == 1 ? '' : 's'}', money(e.value.fold<double>(0, (a, x) => a + x.total))),
                ])),
              ],
            ]);
          },
        ),
        if (!S.isLinked) ...[
        gap16,
        const Lbl('Balance history'),
        StreamBuilder<List<WalletTx>>(
          stream: R.walletTx(S.uid),
          builder: (context, snap) {
            final l = snap.data ?? [];
            if (l.isEmpty) return const Muted('No movements yet.');
            return CardBox(padding: EdgeInsets.zero, child: Column(children: l.map((t) => ListTile(
                  dense: true,
                  leading: Icon(t.type == 'commission' ? Icons.content_cut : t.type == 'membership' ? Icons.workspace_premium_outlined : Icons.add_card_outlined,
                      color: t.amount < 0 ? C.muted : C.ok),
                  title: Text({'commission': 'Commission', 'membership': 'Membership', 'topup': 'Top-up', 'adjust': 'Adjustment'}[t.type] ?? t.type,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${t.note} · ${DateFormat('d MMM, HH:mm').format(DateTime.fromMillisecondsSinceEpoch(t.at))}'),
                  trailing: Text('${t.amount > 0 ? '+' : ''}${money(t.amount)}',
                      style: TextStyle(fontWeight: FontWeight.w700, color: t.amount < 0 ? C.ink : C.ok)),
                )).toList()));
          },
        ),
        ],
      ]),
    );
  }
}

// ---------------- barber profile editor ----------------
class BarberSetupScreen extends StatefulWidget {
  final bool isNew;
  /// shop mode: a barber shop owner adds (edit == null) or edits one of his barbers
  final bool forShop;
  final Barber? edit;
  const BarberSetupScreen({super.key, this.isNew = false, this.forShop = false, this.edit});
  @override
  State<BarberSetupScreen> createState() => _BarberSetupScreenState();
}

class _BarberSetupScreenState extends State<BarberSetupScreen> {
  late Barber b;
  final name = TextEditingController(), bio = TextEditingController(), shopAddr = TextEditingController(), phone = TextEditingController(), homeFee = TextEditingController();
  final svcCtl = <List<TextEditingController>>[];
  bool busy = false, uploading = false;
  bool get creating => widget.forShop ? widget.edit == null : widget.isNew;
  /// a shop barber editing his own profile (shop details stay with the owner)
  bool get linked => !widget.forShop && b.inShop;

  @override
  void initState() {
    super.initState();
    final ex = widget.forShop ? widget.edit : S.barber;
    final sh = S.shop;
    b = ex != null
        ? copyBarber(ex)
        : widget.forShop && sh != null
            ? Barber(uid: R.newBarberId(), ownerId: S.uid, shopId: S.uid, shopName: sh.name, area: K.areas.contains(sh.area) ? sh.area : K.areas.first,
                shop: true, shopAddress: sh.address, homeVisit: false, phone: '',
                hours: Hours(start: sh.hours.start, end: sh.hours.end, days: [...sh.hours.days]),
                services: [Service(name: 'Haircut', price: 12, mins: 40), Service(name: 'Haircut + beard', price: 18, mins: 60), Service(name: 'Beard trim', price: 6, mins: 20)])
            : Barber(uid: S.uid, name: S.name, area: K.areas.first, homeVisit: true, phone: S.user?.phoneNumber ?? '',
            services: [Service(name: 'Haircut', price: 12, mins: 40), Service(name: 'Beard trim', price: 6, mins: 20)]);
    name.text = b.name; bio.text = b.bio; shopAddr.text = b.shopAddress; phone.text = b.phone; homeFee.text = b.homeFee == 0 ? '' : b.homeFee.toStringAsFixed(0);
    for (final s in b.services) {
      svcCtl.add([TextEditingController(text: s.name), TextEditingController(text: s.price.toStringAsFixed(0)), TextEditingController(text: '${s.mins}')]);
    }
  }

  Future<void> addPhotos() async {
    final picks = await ImagePicker().pickMultiImage(maxWidth: 1400, imageQuality: 82);
    if (picks.isEmpty) return;
    setState(() => uploading = true);
    for (final x in picks.take(12)) {
      try {
        final url = await R.uploadImage('barbers/${S.uid}/${R.now}.jpg', await x.readAsBytes());
        b.photos.add(Photo(url, b.styles.isNotEmpty ? b.styles.first : K.styles.first));
      } catch (e) {
        toast('A photo could not be uploaded: ${err(e)}');
      }
    }
    if (mounted) setState(() => uploading = false);
  }

  Future<void> setAvatar() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 600, imageQuality: 85);
    if (x == null) return;
    try {
      b.avatarUrl = await R.uploadImage('barbers/${S.uid}/avatar_${R.now}.jpg', await x.readAsBytes());
      setState(() {});
    } catch (e) {
      toast('Could not upload: ${err(e)}');
    }
  }

  Future<void> unlink() async {
    if (!await confirmDialog(context, 'Unlink ${b.first}? He will no longer see the shop\'s bookings and chats.', ok: 'Unlink', danger: true)) return;
    try {
      await R.call('unlinkBarber', {'barberId': b.uid});
      setState(() => b.linkedUid = '');
      toast('${b.first} unlinked');
    } catch (e) {
      toast('Could not unlink: ${err(e)}');
    }
  }

  Future<void> save() async {
    b.name = name.text.trim();
    b.bio = bio.text.trim();
    b.shopAddress = b.shop ? shopAddr.text.trim() : '';
    b.phone = phone.text.trim();
    b.homeFee = double.tryParse(homeFee.text.trim()) ?? 0;
    b.services = svcCtl
        .map((c) => Service(name: c[0].text.trim(), price: double.tryParse(c[1].text) ?? 0, mins: int.tryParse(c[2].text) ?? 30))
        .where((s) => s.name.isNotEmpty)
        .toList();
    if (b.name.length < 2) return toast('Enter the name clients will see');
    if (!b.homeVisit && !b.shop) return toast('Choose home visits, a shop, or both');
    if (widget.forShop) { b.shop = true; b.shopName = S.shop?.name ?? b.shopName; b.shopAddress = S.shop?.address ?? b.shopAddress; }
    if (b.homeVisit && b.areas.isEmpty) return toast('Choose at least one area you visit');
    if (b.styles.isEmpty) return toast('Choose at least one style');
    if (b.services.isEmpty) return toast('Add at least one service');
    if (toMin(b.hours.end) <= toMin(b.hours.start)) return toast('Check your working hours');
    if (b.hours.days.isEmpty) return toast('Choose your working days');
    if (b.afterOn) {
      if (toMin(b.after.end) <= toMin(b.after.start)) return toast('Check the after-shift hours');
      if (b.areas.isEmpty) return toast('Choose the areas for home visits after the shift');
      b.after.days = [0, 1, 2, 3, 4, 5, 6];
    }
    setState(() => busy = true);
    try {
      if (widget.forShop) {
        if (creating) {
          await R.createShopBarber(b);
        } else {
          await R.updateBarber(b);
        }
        toast(creating ? '${b.first} added to your shop' : 'Saved');
        if (mounted) Navigator.pop(context);
        return;
      }
      if (widget.isNew) {
        await R.createBarber(b);
      } else {
        await R.updateBarber(b);
      }
      if (S.name != b.name) await R.updateUser(S.uid, {'name': b.name});
      await S.reload();
      toast(widget.isNew ? 'Profile submitted! We\'ll verify it shortly.' : 'Saved');
    } catch (e) {
      toast('Could not save: ${err(e)}');
    }
    if (mounted) setState(() => busy = false);
  }

  Widget chips(List<String> all, List<String> sel, {String Function(String)? label}) => Wrap(spacing: 8, runSpacing: 8, children: all.map((a) {
        final on = sel.contains(a);
        return FilterChip(label: Text(label?.call(a) ?? a), selected: on, selectedColor: C.goldSoft, checkmarkColor: C.gold,
            onSelected: (v) => setState(() => v ? sel.add(a) : sel.remove(a)));
      }).toList());

  Future<void> pickTime(bool start, [Hours? target]) async {
    final h = target ?? b.hours;
    final cur = start ? h.start : h.end;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: toMin(cur) ~/ 60, minute: toMin(cur) % 60));
    if (t == null) return;
    setState(() => start ? h.start = toTime(t.hour * 60 + t.minute) : h.end = toTime(t.hour * 60 + t.minute));
  }

  @override
  Widget build(BuildContext context) {
    const dayNames = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.forShop ? (creating ? 'Add a barber' : 'Edit ${b.first}') : widget.isNew ? 'Set up your barber profile' : 'My barber profile'),
        automaticallyImplyLeading: widget.forShop,
        actions: [if (widget.isNew) TextButton(onPressed: R.signOut, child: const Text('Log out'))],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
        Row(children: [
          Avatar(b.name, url: b.avatarUrl, size: 64), gap12,
          OutlinedButton.icon(onPressed: setAvatar, icon: const Icon(Icons.photo_camera_outlined, size: 18), label: const Text('Profile photo')),
        ]),
        gap16,
        TextField(controller: name, decoration: InputDecoration(labelText: widget.forShop ? 'Barber\'s name' : 'Name clients will see')),
        gap12,
        TextField(controller: bio, maxLines: 2, maxLength: 200, decoration: InputDecoration(labelText: widget.forShop ? 'About him' : 'About you', hintText: 'Speciality, years of experience…')),
        if (!linked) TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(
            labelText: widget.forShop ? 'His mobile number' : 'Phone for confirmed clients',
            helperText: widget.forShop ? 'He can log in with this number to see his own bookings and chats' : null, helperMaxLines: 2)),
        if (widget.forShop && b.linkedUid.isNotEmpty) ...[
          gap8,
          CardBox(color: C.okBg, border: null, child: Row(children: [
            const Icon(Icons.link, color: C.ok), gap8,
            Expanded(child: Text('${b.first} is linked – he sees his own bookings and chats', style: const TextStyle(fontSize: 13))),
            TextButton(onPressed: unlink, child: const Text('Unlink')),
          ])),
        ],
        if (widget.forShop) ...[
          gap8,
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Taking bookings'),
              subtitle: const Muted('Switch off when he\'s away or no longer works here'), value: b.active, onChanged: (v) => setState(() => b.active = v)),
        ],
        gap12,
        if (!linked) DropdownButtonFormField<String>(
          initialValue: K.areas.contains(b.area) ? b.area : K.areas.first, isExpanded: true,
          decoration: const InputDecoration(labelText: 'Where you\'re based'),
          items: K.areas.map((a) => DropdownMenuItem(value: a, child: Text(a))).toList(),
          onChanged: (v) => b.area = v ?? b.area,
        ),
        gap16,
        Text('Where do you cut?', style: serif(17)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Home visits'), value: b.homeVisit, onChanged: (v) => setState(() => b.homeVisit = v)),
        if (b.homeVisit) ...[
          const Lbl('Areas you visit'),
          chips(K.areas, b.areas),
          gap12,
          TextField(controller: homeFee, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Home-visit extra (\$, optional)')),
        ],
        if (widget.forShop || linked)
          ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.storefront_outlined), title: Text('Cuts at ${S.shop?.name ?? b.shopName}'), subtitle: Text(S.shop?.address ?? b.shopAddress))
        else ...[
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('I have a shop'), value: b.shop, onChanged: (v) => setState(() => b.shop = v)),
          if (b.shop) TextField(controller: shopAddr, decoration: const InputDecoration(labelText: 'Shop address')),
        ],
        gap16,
        Text('Styles you\'re good at', style: serif(17)),
        gap8,
        chips(K.styles, b.styles),
        gap16,
        Text('Services & prices', style: serif(17)),
        gap8,
        for (var i = 0; i < svcCtl.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Expanded(flex: 5, child: TextField(controller: svcCtl[i][0], decoration: const InputDecoration(labelText: 'Service', isDense: true))), gap4,
              Expanded(flex: 2, child: TextField(controller: svcCtl[i][1], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '\$', isDense: true))), gap4,
              Expanded(flex: 2, child: TextField(controller: svcCtl[i][2], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'min', isDense: true))),
              IconButton(tooltip: 'Remove service', onPressed: () => setState(() => svcCtl.removeAt(i)), icon: const Icon(Icons.close, size: 18)),
            ]),
          ),
        TextButton.icon(onPressed: () => setState(() => svcCtl.add([TextEditingController(), TextEditingController(text: '10'), TextEditingController(text: '30')])),
            icon: const Icon(Icons.add), label: const Text('Add a service')),
        gap8,
        Text('Working hours', style: serif(17)),
        gap8,
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => pickTime(true), child: Text('From ${fmtTime(b.hours.start)}'))), gap8,
          Expanded(child: OutlinedButton(onPressed: () => pickTime(false), child: Text('To ${fmtTime(b.hours.end)}'))),
        ]),
        gap8,
        Wrap(spacing: 6, runSpacing: 6, children: List.generate(7, (i) => FilterChip(
              label: Text(dayNames[i]), selected: b.hours.days.contains(i), selectedColor: C.goldSoft, checkmarkColor: C.gold,
              onSelected: (v) => setState(() => v ? b.hours.days.add(i) : b.hours.days.remove(i))))),
        if (widget.forShop || linked) ...[
          gap16,
          Text('After the shift', style: serif(17)),
          Muted('Home visits outside shop hours. ${widget.forShop ? 'He keeps' : 'You keep'} ${(((S.shop?.afterSplit ?? S.cfg.afterSplit)) * 100).round()}% after Halla2\'s commission + the whole travel fee; the shop gets the rest.', size: 12.5),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Take home visits after the shift'), value: b.afterOn,
              onChanged: (v) => setState(() { b.afterOn = v; if (v) b.homeVisit = true; })),
          if (b.afterOn) Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => pickTime(true, b.after), child: Text('From ${fmtTime(b.after.start)}'))), gap8,
            Expanded(child: OutlinedButton(onPressed: () => pickTime(false, b.after), child: Text('To ${fmtTime(b.after.end)}'))),
          ]),
        ],
        gap16,
        Text('Portfolio', style: serif(17)),
        const Muted('Add at least 6 real photos of your cuts and tag each style. This is what clients look at first.'),
        gap8,
        GridView.count(
          crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 6, crossAxisSpacing: 6, childAspectRatio: 0.8,
          children: [
            Semantics(button: true, label: 'Add photos', child: GestureDetector(
              onTap: uploading ? null : addPhotos,
              child: Container(
                decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(10), border: Border.all(color: C.gold)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  uploading ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: C.gold)) : const Icon(Icons.add_photo_alternate_outlined, color: C.gold),
                  gap4, Text(uploading ? 'Uploading…' : 'Add photos', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
              ),
            )),
            for (var i = 0; i < b.photos.length; i++)
              Stack(fit: StackFit.expand, children: [
                PhotoTile(url: b.photos[i].url, height: 110),
                Positioned(top: 2, right: 2, child: IconButton.filled(
                    tooltip: 'Remove photo', iconSize: 14, constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    style: IconButton.styleFrom(backgroundColor: const Color(0xB8141414)),
                    onPressed: () => setState(() => b.photos.removeAt(i)), icon: const Icon(Icons.close))),
                Positioned(left: 3, right: 3, bottom: 3, child: Container(
                  height: 26, padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(6)),
                  child: DropdownButton<String>(
                    value: K.styles.contains(b.photos[i].tag) ? b.photos[i].tag : K.styles.first, isExpanded: true, isDense: true, underline: const SizedBox(),
                    style: const TextStyle(fontSize: 10.5, color: C.ink),
                    items: K.styles.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                    onChanged: (v) => setState(() => b.photos[i].tag = v ?? b.photos[i].tag),
                  ),
                )),
              ]),
          ],
        ),
        gap24,
        FilledButton(onPressed: busy ? null : save, child: Text(busy ? 'Saving…' : widget.forShop ? (creating ? 'Add barber' : 'Save changes') : widget.isNew ? 'Submit my profile' : 'Save changes')),
      ]),
    );
  }
}

/// Editable copy so unsaved changes don't touch the live profile.
Barber copyBarber(Barber x) => Barber(
      uid: x.uid, name: x.name, bio: x.bio, area: x.area, shopAddress: x.shopAddress, avatarUrl: x.avatarUrl, coverUrl: x.coverUrl,
      status: x.status, phone: x.phone, ownerId: x.ownerId, shopId: x.shopId, shopName: x.shopName, active: x.active, plan: x.plan, areas: [...x.areas], styles: [...x.styles], homeVisit: x.homeVisit, shop: x.shop,
      verified: x.verified, listed: x.listed, homeFee: x.homeFee, ratingSum: x.ratingSum, ratingCount: x.ratingCount,
      replyMins: x.replyMins, trialEndsAt: x.trialEndsAt, nextFeeAt: x.nextFeeAt,
      afterOn: x.afterOn, after: Hours(start: x.after.start, end: x.after.end, days: [...x.after.days]), owesShop: x.owesShop,
      services: x.services.map((s) => Service(name: s.name, price: s.price, mins: s.mins)).toList(),
      photos: x.photos.map((p) => Photo(p.url, p.tag)).toList(),
      hours: Hours(start: x.hours.start, end: x.hours.end, days: [...x.hours.days]),
    );


/// Basic / Pro plan switcher (Halla2 plans for barbers and shops).
class _PlanPicker extends StatefulWidget {
  final String current;
  const _PlanPicker({required this.current});
  @override
  State<_PlanPicker> createState() => _PlanPickerState();
}

class _PlanPickerState extends State<_PlanPicker> {
  bool busy = false;
  Future<void> pick(String id) async {
    if (id == widget.current || busy) return;
    final p = S.cfg.plan(id, shop: S.isShop);
    if (!await confirmDialog(context, 'Switch to ${p.name}: ${p.fee > 0 ? '${money(p.fee)}/month' : 'no monthly fee'} + ${(p.rate * 100).round()}% per booking? It applies to new bookings and your next monthly fee.', ok: 'Switch to ${p.name}')) return;
    setState(() => busy = true);
    try {
      await R.call('setPlan', {'plan': id});
      toast('You\'re on ${p.name} now');
    } catch (e) {
      toast('Could not switch: ${err(e)}');
    }
    if (mounted) setState(() => busy = false);
  }

  Widget card(Plan p, String tag) {
    final on = widget.current == p.id;
    return Expanded(child: Semantics(
      button: true, selected: on, label: '${p.name} plan',
      child: GestureDetector(
        onTap: () => pick(p.id),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: on ? C.goldSoft : C.card, borderRadius: BorderRadius.circular(16),
              border: Border.all(color: on ? C.gold : C.line2, width: on ? 2 : 1)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)), const Spacer(), if (on) const Icon(Icons.check_circle, color: C.gold, size: 18)]),
            gap4,
            Text(p.fee > 0 ? '${money(p.fee)}/mo' : 'Free', style: serif(20)),
            Text('+ ${(p.rate * 100).round()}% per booking', style: const TextStyle(fontSize: 12.5)),
            gap4,
            Muted(tag, size: 11.5),
          ]),
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Lbl('Your plan'),
        Row(children: [
          card(S.cfg.plan('basic', shop: S.isShop), S.isShop ? 'Best to start' : 'Pay only when you earn'), gap8,
          card(S.cfg.plan('pro', shop: S.isShop), S.isShop ? 'Best if you get many bookings' : 'Cheaper from ~\$${(S.cfg.pro.fee / (S.cfg.basic.rate - S.cfg.pro.rate)).round()}/month in bookings'),
        ]),
      ]);
}
