import 'package:flutter/material.dart';
import '../config.dart';
import '../models.dart';
import '../repo.dart';
import '../session.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'chat.dart';

// ---------------- choose services, day, time ----------------
class BookScreen extends StatefulWidget {
  final Barber barber;
  const BookScreen({super.key, required this.barber});
  @override
  State<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends State<BookScreen> {
  Barber get b => widget.barber;
  final sel = <int>{0};
  int people = 1;
  late String type, area, date;
  String? time;
  List<String> slots = [];
  bool loadingSlots = true;
  final address = TextEditingController(), note = TextEditingController();
  final days = List.generate(7, (i) => addDays(todayISO(), i));

  @override
  void initState() {
    super.initState();
    final p = S.prefs;
    type = b.homeVisit && (p.where != 'shop' || !b.shop) ? 'home' : 'shop';
    area = b.areas.contains(p.area) ? p.area : (b.areas.isNotEmpty ? b.areas.first : p.area);
    address.text = S.profile?['address'] ?? '';
    date = days.first;
    loadSlots();
  }

  int get mins => sel.fold<int>(0, (a, i) => a + b.services[i].mins) * people;
  double get subtotal => sel.fold<double>(0, (a, i) => a + b.services[i].price) * people;
  /// travel fee for home visits, by distance from the barber's area (gas + his time), or more if the barber asks more
  double get fee => type == 'home' ? S.cfg.travelFee(b.area, area, b.homeFee) : 0;

  Future<void> loadSlots() async {
    setState(() { loadingSlots = true; time = null; });
    try {
      final taken = await R.busy(b.uid, date);
      slots = freeSlots(hours: b.hours, date: date, taken: taken, durMins: mins);
      // shop barbers can also take home visits after their shift
      if (type == 'home' && b.inShop && b.afterOn) {
        final extra = freeSlots(hours: b.after, date: date, taken: taken, durMins: mins);
        slots = {...slots, ...extra}.toList()..sort((x, y) => toMin(x).compareTo(toMin(y)));
      }
    } catch (e) {
      slots = [];
    }
    if (mounted) setState(() => loadingSlots = false);
  }

  void next() {
    if (sel.isEmpty) return toast('Choose at least one service');
    if (time == null) return toast('Choose a time');
    if (type == 'home' && address.text.trim().length < 5) return toast('Add your address');
    final svcs = (sel.toList()..sort()).map((i) => b.services[i].toMap()).toList();
    final start = startMs(date, time!);
    S.draft = {
      'barberId': b.uid, 'barberName': b.name, 'ownerId': b.ownerId, if (b.linkedUid.isNotEmpty) 'barberUid': b.linkedUid, 'shopId': b.shopId, 'shopName': b.shopName, 'services': svcs, 'people': people, 'type': type,
      'area': type == 'home' ? area : b.area, 'address': type == 'home' ? address.text.trim() : (b.shopAddress.isNotEmpty ? b.shopAddress : b.area),
      'date': date, 'time': time, 'endTime': toTime(toMin(time!) + mins), 'startAt': start, 'endAt': start + mins * 60000, 'mins': mins,
      'subtotal': subtotal, 'homeFee': fee, 'total': subtotal + fee, 'note': note.text.trim(),
      if (type == 'home') 'travelKm': roadKm(b.area, area).round(),
    };
    push(context, const ConfirmScreen());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Book with ${b.first}')),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
          const Lbl('Services'),
          CardBox(padding: EdgeInsets.zero, child: Column(children: [
            for (var i = 0; i < b.services.length; i++)
              CheckboxListTile(
                value: sel.contains(i), controlAffinity: ListTileControlAffinity.leading,
                title: Text(b.services[i].name), subtitle: Text('${b.services[i].mins} min'),
                secondary: Text(money(b.services[i].price), style: const TextStyle(fontWeight: FontWeight.w700)),
                onChanged: (v) { setState(() => v == true ? sel.add(i) : sel.remove(i)); loadSlots(); },
              ),
          ])),
          gap12,
          Row(children: [
            const Lbl('People'), const Spacer(),
            IconButton.outlined(tooltip: 'Fewer people', onPressed: people > 1 ? () { setState(() => people--); loadSlots(); } : null, icon: const Icon(Icons.remove)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('$people', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
            IconButton.outlined(tooltip: 'More people', onPressed: people < 4 ? () { setState(() => people++); loadSlots(); } : null, icon: const Icon(Icons.add)),
          ]),
          if (b.homeVisit && b.shop) ...[
            gap8,
            SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'home', label: Text('At my place')), ButtonSegment(value: 'shop', label: Text('At the shop'))],
              selected: {type}, onSelectionChanged: (s) { setState(() => type = s.first); loadSlots(); },
            ),
          ],
          const Lbl('Day'),
          Row(children: days.map((d) {
            final on = d == date;
            final dt = DateTime.parse('${d}T12:00:00');
            final label = d == days.first ? 'Today' : const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][dt.weekday % 7];
            return Expanded(child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Semantics(
                button: true, selected: on, excludeSemantics: true, label: '$label ${dt.day}',
                child: GestureDetector(
                  onTap: () { setState(() => date = d); loadSlots(); },
                  child: Container(
                    height: 60,
                    decoration: BoxDecoration(color: on ? C.ink : C.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? C.ink : C.line)),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(label, style: TextStyle(fontSize: 10.5, color: on ? C.goldLight : C.muted)),
                      Text('${dt.day}', style: serif(18, color: on ? Colors.white : C.ink)),
                    ]),
                  ),
                ),
              ),
            ));
          }).toList()),
          const Lbl('Available times'),
          if (loadingSlots)
            const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator(color: C.gold)))
          else if (slots.isEmpty)
            const Muted('No free times this day. Try another day.')
          else
            Wrap(spacing: 8, runSpacing: 8, children: slots.map((t) {
              final on = t == time;
              return SizedBox(width: 80, child: Semantics(
                button: true, selected: on, excludeSemantics: true, label: fmtTime(t),
                child: GestureDetector(
                  onTap: () => setState(() => time = t),
                  child: Container(
                    height: 44, alignment: Alignment.center,
                    decoration: BoxDecoration(color: on ? C.gold : C.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? C.gold : C.line)),
                    child: Text(fmtTime(t), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: on ? Colors.white : C.ink)),
                  ),
                ),
              ));
            }).toList()),
          if (type == 'home') ...[
            const Lbl('Address'),
            DropdownButtonFormField<String>(
              initialValue: b.areas.contains(area) ? area : null, isExpanded: true,
              items: b.areas.map((a) => DropdownMenuItem(value: a, child: Text(a))).toList(),
              onChanged: (v) => setState(() => area = v ?? area),
            ),
            gap8,
            TextField(controller: address, decoration: const InputDecoration(labelText: 'Street, building, floor')),
          ] else ...[
            gap12,
            CardBox(child: Row(children: [const Icon(Icons.place_outlined, size: 18, color: C.muted), gap8,
              Expanded(child: Text(b.shopAddress.isNotEmpty ? b.shopAddress : b.area))])),
          ],
          gap12,
          TextField(controller: note, maxLines: 2, decoration: const InputDecoration(labelText: 'Note for the barber (optional)', hintText: 'e.g. keep it longer on top')),
        ]),
        bottomNavigationBar: BottomBar(child: Row(children: [
          Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Muted('${sel.length} service${sel.length == 1 ? '' : 's'} · $people ${people == 1 ? 'person' : 'people'}', size: 12),
            Text(money(subtotal + fee), style: serif(20)),
          ]),
          gap12,
          Expanded(child: FilledButton(onPressed: next, child: const Text('Continue'))),
        ])),
      );
}

// ---------------- confirm & send ----------------
class ConfirmScreen extends StatefulWidget {
  const ConfirmScreen({super.key});
  @override
  State<ConfirmScreen> createState() => _ConfirmScreenState();
}

class _ConfirmScreenState extends State<ConfirmScreen> {
  String pay = 'cash';
  bool busy = false;

  Future<void> send() async {
    final d = S.draft;
    if (d == null) return;
    setState(() => busy = true);
    try {
      final id = await R.createBooking({
        ...d, 'payment': pay, 'clientId': S.uid, 'clientName': S.name, 'clientPhone': S.user!.phoneNumber ?? S.profile?['phone'] ?? '',
      });
      if (d['type'] == 'home' && d['address'] != S.profile?['address']) {
        await R.updateUser(S.uid, {'address': d['address']});
        S.profile?['address'] = d['address'];
      }
      final tid = R.threadId(S.uid, d['barberId']);
      await R.ensureThread(tid, {'clientId': S.uid, 'barberId': d['barberId'], 'ownerId': d['ownerId'] ?? d['barberId'], if (d['barberUid'] != null) 'barberUid': d['barberUid'], 'clientName': S.name, 'barberName': d['barberName']});
      S.draft = null;
      toast('Request sent!');
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      push(context, BookingDetailScreen(id: id));
    } catch (e) {
      setState(() => busy = false);
      toast('Could not send the booking: ${err(e)}');
    }
  }

  Widget payOpt(String v, String title, String sub, {bool enabled = true}) => Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: CardBox(
            border: pay == v ? C.gold : C.line,
            padding: EdgeInsets.zero,
            child: RadioListTile<String>(
              value: v, groupValue: pay, activeColor: C.gold,
              onChanged: enabled ? (x) => setState(() => pay = x!) : null,
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(sub),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final d = S.draft;
    if (d == null) return Scaffold(appBar: AppBar(), body: const EmptyState(Icons.error_outline, 'Nothing to confirm'));
    final svcs = (d['services'] as List).map((e) => Service.from(e as Map)).toList();
    final people = d['people'] as int;
    return Scaffold(
      appBar: AppBar(title: const Text('Confirm booking')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
        CardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Avatar(d['barberName'], size: 44), gap12, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d['barberName'], style: const TextStyle(fontWeight: FontWeight.w700)),
            Muted(d['type'] == 'home' ? 'Home visit' : 'At the shop'),
          ])]),
          gap12,
          Row(children: [
            Expanded(child: Mini('When', '${fmtDay(d['date'])}, ${fmtTime(d['time'])}')), gap8,
            Expanded(child: Mini('Where', d['type'] == 'home' ? d['area'] : 'Shop, ${d['area']}')),
          ]),
          gap8,
          ...svcs.map((s) => Row2('${s.name}${people > 1 ? ' × $people' : ''}', money(s.price * people))),
          if ((d['homeFee'] as num) > 0) Row2('Travel fee${d['travelKm'] != null && d['travelKm'] > 0 ? ' · ~${d['travelKm']} km' : ''} (all to the barber)', money(d['homeFee']), muted: true),
          const Divider(color: C.line),
          Row(children: [const Text('Total', style: TextStyle(fontWeight: FontWeight.w700)), const Spacer(), Text(money(d['total']), style: serif(20))]),
        ])),
        const Lbl('Pay the barber with'),
        payOpt('cash', 'Cash', 'Pay the barber after your haircut'),
        payOpt('whish', 'Whish Money', 'Transfer to the barber\'s Whish after the cut'),
        payOpt('card', 'Card', 'Coming soon', enabled: false),
        gap8,
        const Muted('The barber confirms your request in the app and you get a notification. Free cancellation until '
            '${K.freeCancelHours} hours before.'),
      ]),
      bottomNavigationBar: BottomBar(child: FilledButton(onPressed: busy ? null : send, child: Text(busy ? 'Sending…' : 'Send booking request'))),
    );
  }
}

// ---------------- list rows ----------------
class BookingRow extends StatelessWidget {
  final Booking b;
  final bool forBarber;
  const BookingRow(this.b, {super.key, this.forBarber = false});
  @override
  Widget build(BuildContext context) {
    final who = forBarber ? b.clientName : b.barberName;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardBox(
        label: 'Booking with $who',
        onTap: () => push(context, BookingDetailScreen(id: b.id)),
        child: Row(children: [
          SizedBox(width: 76, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(fmtTime(b.time), style: const TextStyle(fontWeight: FontWeight.w700)), Muted(fmtDay(b.date), size: 12),
          ])),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(who, style: const TextStyle(fontWeight: FontWeight.w700)),
            Muted('${forBarber && b.shopName.isNotEmpty && !S.isLinked ? 'with ${b.barberName.split(' ').first} · ' : ''}${b.serviceNames}${b.people > 1 ? ' · ${b.people} people' : ''} · ${b.type == 'home' ? 'Home, ${b.area}' : 'Shop'}', size: 12.5),
          ])),
          gap8,
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            StatusChip(b.status, forBarber: forBarber), gap4, Text(money(b.total), style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        ]),
      ),
    );
  }
}

class BookingsScreen extends StatelessWidget {
  const BookingsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My bookings')),
        body: StreamBuilder<List<Booking>>(
          stream: R.bookingsFor(S.uid, asBarber: false),
          builder: (context, snap) {
            if (snap.hasError) return EmptyState(Icons.wifi_off, 'Could not load bookings.\n${snap.error}');
            if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: C.gold));
            final list = snap.data!;
            if (list.isEmpty) return const EmptyState(Icons.calendar_today_outlined, 'No bookings yet. Find a barber in Match.');
            final up = list.where((b) => ['requested', 'accepted', 'on_way'].contains(b.status)).toList()..sort((a, c) => a.startAt.compareTo(c.startAt));
            final past = list.where((b) => !up.contains(b)).toList();
            return ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
              if (up.isNotEmpty) ...[const Lbl('Upcoming'), ...up.map((b) => BookingRow(b))],
              if (past.isNotEmpty) ...[const Lbl('Past'), ...past.map((b) => BookingRow(b))],
            ]);
          },
        ),
      );
}

// ---------------- booking detail (both sides) ----------------
class BookingDetailScreen extends StatelessWidget {
  final String id;
  const BookingDetailScreen({super.key, required this.id});

  Future<void> act(BuildContext context, Booking b, String what) async {
    try {
      switch (what) {
        case 'accept':
          final bd = S.isShop ? await R.getBarber(b.barberId) : S.barber;
          final ph = (bd?.phone.isNotEmpty == true) ? bd!.phone : (S.isShop ? (S.shop?.phone ?? '') : '');
          await R.updateBooking(id, {'status': 'accepted', 'barberPhone': ph.isNotEmpty ? ph : (S.user!.phoneNumber ?? '')});
          toast('Booking confirmed. ${b.clientName.split(' ').first} has been notified.');
          break;
        case 'decline':
          if (!await confirmDialog(context, 'Decline this booking?', ok: 'Decline', danger: true)) return;
          await R.updateBooking(id, {'status': 'declined'});
          break;
        case 'onway':
          await R.updateBooking(id, {'status': 'on_way'});
          toast('Client notified you\'re on the way');
          break;
        case 'done':
          if (!await confirmDialog(context, b.commissionRate == 0 ? 'Mark this cut as done? It\'s your first month – no Halla2 commission.' : 'Mark this cut as done? Halla2\'s ${(b.commissionRate * 100).round()}% of the service (${money(commissionFor(b.service, b.commissionRate))}) will be deducted from the Halla2 balance. The travel fee is all yours.', ok: 'Mark as done')) return;
          await R.updateBooking(id, {'status': 'done', 'doneAt': R.now});
          toast('Marked as done');
          break;
        case 'bcancel':
          if (!await confirmDialog(context, 'Cancel this confirmed booking? The client will be notified.', ok: 'Cancel booking', danger: true)) return;
          await R.updateBooking(id, {'status': 'cancelled', 'cancelledBy': 'barber'});
          break;
        case 'cancel':
          final late = (b.startAt - R.now) / 3.6e6 < K.freeCancelHours;
          if (!await confirmDialog(context, late
              ? 'It\'s less than ${K.freeCancelHours} hours before your booking. Cancelling now counts as a late cancellation. Cancel anyway?'
              : 'Cancel this booking?', ok: 'Cancel booking', danger: true)) return;
          await R.updateBooking(id, {'status': 'cancelled', 'cancelledBy': 'client', 'lateCancel': late});
          break;
      }
    } catch (e) {
      toast('Could not update: ${err(e)}');
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<Booking?>(
        stream: R.watchBooking(id),
        builder: (context, snap) {
          if (snap.hasError) return Scaffold(appBar: AppBar(), body: EmptyState(Icons.error_outline, 'Could not load booking.\n${snap.error}'));
          if (!snap.hasData) return Scaffold(appBar: AppBar(title: const Text('Booking')), body: const Center(child: CircularProgressIndicator(color: C.gold)));
          final b = snap.data;
          if (b == null) return Scaffold(appBar: AppBar(), body: const EmptyState(Icons.error_outline, 'Booking not found'));
          final asBarber = b.ownerId == S.user?.uid || (b.barberUid.isNotEmpty && b.barberUid == S.user?.uid);
          final steps = b.type == 'home' ? ['requested', 'accepted', 'on_way', 'done'] : ['requested', 'accepted', 'done'];
          final idx = steps.indexOf(b.status);
          final stopped = ['declined', 'cancelled', 'expired'].contains(b.status);
          final other = asBarber ? b.clientName : b.barberName;
          final live = ['accepted', 'on_way'].contains(b.status);
          final phone = live ? (asBarber ? b.clientPhone : b.barberPhone) : '';
          final commission = b.commissionCharged ? b.commission : commissionFor(b.service, b.commissionRate);
          final rest = b.service - commission;
          final bShare = b.commissionCharged && b.afterHours ? b.barberShare : (rest * b.afterSplit * 100).round() / 100;
          final sShare = b.commissionCharged && b.afterHours ? b.shopShare : ((rest - bShare) * 100).round() / 100;
          final chat = asBarber ? ChatScreen(otherId: b.clientId, asBarber: true, barberId: b.barberId) : ChatScreen(otherId: b.barberId, asBarber: false);
          Widget? actions;
          if (asBarber) {
            if (b.status == 'requested') {
              actions = Row(children: [
                OutlinedButton(onPressed: () => act(context, b, 'decline'), child: const Text('Decline')), gap8,
                Expanded(child: FilledButton(onPressed: () => act(context, b, 'accept'), child: const Text('Accept'))),
              ]);
            } else if (b.status == 'accepted') {
              actions = Row(children: [
                OutlinedButton(onPressed: () => act(context, b, 'bcancel'), child: const Text('Cancel')), gap8,
                Expanded(child: b.type == 'home'
                    ? FilledButton.icon(onPressed: () => act(context, b, 'onway'), icon: const Icon(Icons.directions_car_outlined, size: 18), label: const Text('On my way'))
                    : FilledButton(onPressed: () => act(context, b, 'done'), child: const Text('Mark as done'))),
              ]);
            } else if (b.status == 'on_way') {
              actions = FilledButton(onPressed: () => act(context, b, 'done'), child: const Text('Mark as done'));
            }
          } else {
            if (['requested', 'accepted'].contains(b.status)) {
              actions = OutlinedButton(onPressed: () => act(context, b, 'cancel'), child: const Text('Cancel booking'));
            } else if (b.status == 'done' && !b.reviewed) {
              actions = FilledButton(onPressed: () => push(context, ReviewScreen(booking: b)), child: Text('Rate ${b.barberName.split(' ').first}'));
            }
          }
          return Scaffold(
            appBar: AppBar(title: const Text('Booking')),
            body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
              CardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Avatar(other), gap12,
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(other, style: const TextStyle(fontWeight: FontWeight.w700)), Muted(asBarber ? (b.shopName.isNotEmpty && !S.isLinked ? 'Client · with ${b.barberName}' : 'Client') : (b.shopName.isNotEmpty ? 'Your barber · ${b.shopName}' : 'Your barber')),
                  ])),
                  StatusChip(b.status, forBarber: asBarber),
                ]),
                if (!stopped) ...[
                  gap12,
                  Row(children: [
                    for (var i = 0; i < steps.length; i++) ...[
                      if (i > 0) gap4,
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(height: 5, decoration: BoxDecoration(color: i <= idx ? C.gold : C.line, borderRadius: BorderRadius.circular(3))),
                        gap4,
                        Text(const {'requested': 'Requested', 'accepted': 'Confirmed', 'on_way': 'On the way', 'done': 'Done'}[steps[i]]!,
                            style: TextStyle(fontSize: 11, color: i <= idx ? C.ink : C.muted, fontWeight: i <= idx ? FontWeight.w600 : FontWeight.w400)),
                      ])),
                    ],
                  ]),
                ],
                gap12,
                Row(children: [
                  Expanded(child: Mini('When', '${fmtDay(b.date)}, ${fmtTime(b.time)}')), gap8,
                  Expanded(child: Mini('Where', b.type == 'home' ? 'Home, ${b.area}' : 'Shop')),
                ]),
                gap8,
                if (!asBarber || !['requested', 'declined', 'cancelled', 'expired'].contains(b.status))
                  Row(children: [const Icon(Icons.place_outlined, size: 16), gap4, Expanded(child: Text(b.address, style: const TextStyle(fontSize: 13)))])
                else
                  const Row(children: [Icon(Icons.lock_outline, size: 16, color: C.muted), gap4, Muted('Exact address unlocks when you accept.')]),
                if (asBarber && b.afterHours) ...[gap8, const Tag('After your shift · home visit', bg: C.goldSoft, fg: Color(0xFF6B5226), border: null)],
                if (asBarber && b.clientLateCancels > 0) ...[
                  gap8,
                  Row(children: [const Icon(Icons.warning_amber_rounded, size: 16, color: C.no), gap4,
                    Expanded(child: Text('${b.clientName.split(' ').first} cancelled late ${b.clientLateCancels} time${b.clientLateCancels == 1 ? '' : 's'} before', style: const TextStyle(fontSize: 12.5, color: C.no)))]),
                ],
                gap8,
                ...b.services.map((s) => Row2('${s.name}${b.people > 1 ? ' × ${b.people}' : ''}', money(s.price * b.people))),
                if (b.homeFee > 0) Row2('Travel fee (to the barber)', money(b.homeFee), muted: true),
                const Divider(color: C.line),
                Row(children: [Text(asBarber ? 'Client pays you' : 'Total', style: const TextStyle(fontWeight: FontWeight.w700)), const Spacer(), Text(money(b.total), style: serif(20))]),
                if (asBarber) ...[
                  Row2(b.commissionRate == 0 ? 'Halla2 commission (free month)' : 'Halla2 ${(b.commissionRate * 100).round()}% of the service${S.isLinked ? ' (paid by the shop)' : ' (from your balance)'}', '-${money(commission)}', muted: true),
                  if (b.afterHours) ...[
                    Row2('After-hours visit · barber ${(b.afterSplit * 100).round()}%', money(bShare + b.homeFee), bold: true),
                    Row2('Shop ${(100 - b.afterSplit * 100).round()}%', money(sShare), muted: true),
                    Muted('${b.barberName.split(' ').first} collects the cash and owes the shop ${money(sShare + commission)} (its share + the commission it paid).', size: 12),
                  ] else
                  Row2('You keep', money(b.total - commission), bold: true),
                ],
                Muted(b.payment == 'whish' ? 'Paid by Whish transfer to the barber' : 'Paid in cash to the barber', size: 12),
                if (b.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('“${b.note}”', style: const TextStyle(fontStyle: FontStyle.italic))),
                if (phone.isNotEmpty) ...[
                  gap12,
                  OutlinedButton.icon(onPressed: () => openUrl('tel:$phone'), icon: const Icon(Icons.phone_outlined, size: 18), label: Text('Call ${other.split(' ').first}')),
                ],
              ])),
              gap12,
              if (b.status == 'requested' && !asBarber) Muted('Waiting for ${b.barberName.split(' ').first} to confirm. You\'ll get a notification.', align: TextAlign.center),
              if (b.status == 'done' && b.reviewed && !asBarber) const Muted('Thanks for your review!', align: TextAlign.center),
              gap8,
              OutlinedButton.icon(onPressed: () => push(context, chat), icon: const Icon(Icons.chat_bubble_outline, size: 18), label: Text('Chat with ${other.split(' ').first}')),
              gap8,
              TextButton.icon(onPressed: () => openUrl('https://wa.me/${S.cfg.supportWhatsApp}'), icon: const Icon(Icons.shield_outlined, size: 18), label: const Text('Help & safety')),
            ]),
            bottomNavigationBar: actions == null ? null : BottomBar(child: actions),
          );
        },
      );
}

// ---------------- review ----------------
class ReviewScreen extends StatefulWidget {
  final Booking booking;
  const ReviewScreen({super.key, required this.booking});
  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  int rating = 5;
  final tags = <String>{};
  final text = TextEditingController();
  bool busy = false;
  static const allTags = ['Exactly like the photo', 'On time', 'Clean & tidy', 'Great with kids', 'Friendly'];

  Future<void> save() async {
    setState(() => busy = true);
    final b = widget.booking;
    try {
      await R.addReview(b.barberId, b.id, {
        'bookingId': b.id, 'clientId': S.uid, 'clientName': S.name.split(' ').first, 'rating': rating,
        'text': text.text.trim(), 'tags': tags.toList(),
      });
      await R.updateBooking(b.id, {'reviewed': true, 'rating': rating});
      toast('Thanks for your review!');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => busy = false);
      toast('Could not send review: ${err(e)}');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Rate your cut')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Center(child: Avatar(widget.booking.barberName, size: 64)),
          gap12,
          Text('How was your cut with ${widget.booking.barberName.split(' ').first}?', textAlign: TextAlign.center, style: serif(22)),
          gap12,
          Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(5, (i) => IconButton(
                tooltip: '${i + 1} stars',
                onPressed: () => setState(() => rating = i + 1),
                icon: Icon(i < rating ? Icons.star : Icons.star_border, size: 38, color: C.gold)))),
          gap8,
          Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: allTags.map((t) => FilterChip(
                label: Text(t), selected: tags.contains(t), selectedColor: C.goldSoft,
                onSelected: (v) => setState(() => v ? tags.add(t) : tags.remove(t)))).toList()),
          gap16,
          TextField(controller: text, maxLines: 3, maxLength: 400, decoration: const InputDecoration(labelText: 'Tell others about it')),
          gap8,
          FilledButton(onPressed: busy ? null : save, child: const Text('Send review')),
        ]),
      );
}
