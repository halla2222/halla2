import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../config.dart';
import '../models.dart';
import '../repo.dart';
import '../session.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import 'barber.dart';
import 'client.dart';

/// Barber shop owner: create / edit the shop (name, area, address, hours, photos).
class ShopSetupScreen extends StatefulWidget {
  final bool isNew;
  const ShopSetupScreen({super.key, this.isNew = false});
  @override
  State<ShopSetupScreen> createState() => _ShopSetupScreenState();
}

class _ShopSetupScreenState extends State<ShopSetupScreen> {
  late Shop s;
  final name = TextEditingController(), bio = TextEditingController(), address = TextEditingController(), phone = TextEditingController();
  bool busy = false, uploading = false;

  @override
  void initState() {
    super.initState();
    final ex = S.shop;
    s = ex != null
        ? Shop(uid: ex.uid, name: ex.name, bio: ex.bio, area: ex.area, address: ex.address, phone: ex.phone, avatarUrl: ex.avatarUrl,
            coverUrl: ex.coverUrl, photos: ex.photos.map((p) => Photo(p.url, p.tag)).toList(),
            hours: Hours(start: ex.hours.start, end: ex.hours.end, days: [...ex.hours.days]), afterSplit: ex.afterSplit)
        : Shop(uid: S.uid, area: K.areas.first, phone: S.profile?['phone'] ?? S.user?.phoneNumber ?? '');
    name.text = s.name; bio.text = s.bio; address.text = s.address; phone.text = s.phone;
  }

  Future<void> setLogo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 600, imageQuality: 85);
    if (x == null) return;
    try {
      s.avatarUrl = await R.uploadImage('barbers/${S.uid}/shop_logo_${R.now}.jpg', await x.readAsBytes());
      setState(() {});
    } catch (e) {
      toast('Could not upload: ${err(e)}');
    }
  }

  Future<void> addPhotos() async {
    final picks = await ImagePicker().pickMultiImage(maxWidth: 1400, imageQuality: 82);
    if (picks.isEmpty) return;
    setState(() => uploading = true);
    for (final x in picks.take(10)) {
      try {
        s.photos.add(Photo(await R.uploadImage('barbers/${S.uid}/shop_${R.now}.jpg', await x.readAsBytes()), 'Shop'));
      } catch (e) {
        toast('A photo could not be uploaded: ${err(e)}');
      }
    }
    if (s.coverUrl.isEmpty && s.photos.isNotEmpty) s.coverUrl = s.photos.first.url;
    if (mounted) setState(() => uploading = false);
  }

  Future<void> pickTime(bool start) async {
    final cur = start ? s.hours.start : s.hours.end;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: toMin(cur) ~/ 60, minute: toMin(cur) % 60));
    if (t == null) return;
    setState(() => start ? s.hours.start = toTime(t.hour * 60 + t.minute) : s.hours.end = toTime(t.hour * 60 + t.minute));
  }

  Future<void> save() async {
    s.name = name.text.trim();
    s.bio = bio.text.trim();
    s.address = address.text.trim();
    s.phone = phone.text.trim();
    if (s.name.length < 2) return toast('Enter your shop\'s name');
    if (s.address.length < 4) return toast('Enter the shop address');
    if (toMin(s.hours.end) <= toMin(s.hours.start)) return toast('Check your opening hours');
    if (s.hours.days.isEmpty) return toast('Choose your opening days');
    setState(() => busy = true);
    try {
      if (widget.isNew) {
        await R.createShop(s);
      } else {
        await R.updateShop(s);
      }
      await S.reload();
      toast(widget.isNew ? 'Shop created! Now add your barbers.' : 'Saved');
      if (!widget.isNew && mounted) Navigator.pop(context);
    } catch (e) {
      toast('Could not save: ${err(e)}');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    const dayNames = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? 'Set up your barber shop' : 'Shop profile'),
        automaticallyImplyLeading: !widget.isNew,
        actions: [if (widget.isNew) TextButton(onPressed: R.signOut, child: const Text('Log out'))],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
        Row(children: [
          Avatar(s.name.isEmpty ? 'Shop' : s.name, url: s.avatarUrl, size: 64), gap12,
          OutlinedButton.icon(onPressed: setLogo, icon: const Icon(Icons.photo_camera_outlined, size: 18), label: const Text('Shop logo')),
        ]),
        gap16,
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Shop name', hintText: 'e.g. Fade Factory')),
        gap12,
        TextField(controller: bio, maxLines: 2, maxLength: 200, decoration: const InputDecoration(labelText: 'About the shop', hintText: 'What makes your shop special')),
        DropdownButtonFormField<String>(
          initialValue: K.areas.contains(s.area) ? s.area : K.areas.first, isExpanded: true,
          decoration: const InputDecoration(labelText: 'Area'),
          items: K.areas.map((a) => DropdownMenuItem(value: a, child: Text(a))).toList(),
          onChanged: (v) => s.area = v ?? s.area,
        ),
        gap12,
        TextField(controller: address, decoration: const InputDecoration(labelText: 'Shop address', hintText: 'Street, building, landmark')),
        gap12,
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Shop phone')),
        gap16,
        Text('Opening hours', style: serif(17)),
        gap8,
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => pickTime(true), child: Text('From ${fmtTime(s.hours.start)}'))), gap8,
          Expanded(child: OutlinedButton(onPressed: () => pickTime(false), child: Text('To ${fmtTime(s.hours.end)}'))),
        ]),
        gap8,
        Wrap(spacing: 6, runSpacing: 6, children: List.generate(7, (i) => FilterChip(
              label: Text(dayNames[i]), selected: s.hours.days.contains(i), selectedColor: C.goldSoft, checkmarkColor: C.gold,
              onSelected: (v) => setState(() => v ? s.hours.days.add(i) : s.hours.days.remove(i))))),
        gap16,
        Text('After-shift home visits', style: serif(17)),
        Muted('When one of your barbers does a home visit outside his shift: Halla2 takes its commission, then he keeps ${(s.afterSplit * 100).round()}% and the shop ${(100 - s.afterSplit * 100).round()}%. The travel fee is all his.', size: 12.5),
        Slider(value: s.afterSplit, min: 0.5, max: 0.8, divisions: 6, label: 'Barber ${(s.afterSplit * 100).round()}%', activeColor: C.gold,
            onChanged: (v) => setState(() => s.afterSplit = (v * 100).round() / 100)),
        gap16,
        Text('Shop photos', style: serif(17)),
        const Muted('The inside of your shop, the chairs, the vibe. Each barber\'s cut photos go on his own profile.'),
        gap8,
        GridView.count(
          crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 6, crossAxisSpacing: 6,
          children: [
            Semantics(button: true, label: 'Add shop photos', child: GestureDetector(
              onTap: uploading ? null : addPhotos,
              child: Container(
                decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(10), border: Border.all(color: C.gold)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  uploading ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: C.gold)) : const Icon(Icons.add_photo_alternate_outlined, color: C.gold),
                  gap4, Text(uploading ? 'Uploading…' : 'Add photos', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
              ),
            )),
            for (var i = 0; i < s.photos.length; i++)
              Stack(fit: StackFit.expand, children: [
                PhotoTile(url: s.photos[i].url, height: 110),
                Positioned(top: 2, right: 2, child: IconButton.filled(
                    tooltip: 'Remove photo', iconSize: 14, constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    style: IconButton.styleFrom(backgroundColor: const Color(0xB8141414)),
                    onPressed: () => setState(() {
                      if (s.coverUrl == s.photos[i].url) s.coverUrl = '';
                      s.photos.removeAt(i);
                      if (s.coverUrl.isEmpty && s.photos.isNotEmpty) s.coverUrl = s.photos.first.url;
                    }), icon: const Icon(Icons.close))),
              ]),
          ],
        ),
        gap24,
        FilledButton(onPressed: busy ? null : save, child: Text(busy ? 'Saving…' : widget.isNew ? 'Create my shop' : 'Save changes')),
      ]),
    );
  }
}

/// Shop owner: the shop's barbers – add, edit, switch off.
class ShopBarbersScreen extends StatelessWidget {
  const ShopBarbersScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My barbers'), automaticallyImplyLeading: false, actions: [
          TextButton.icon(onPressed: () => push(context, const ShopSetupScreen()), icon: const Icon(Icons.storefront_outlined, size: 18), label: const Text('Shop profile')),
        ]),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: C.ink, foregroundColor: Colors.white,
          onPressed: () => push(context, const BarberSetupScreen(forShop: true)),
          icon: const Icon(Icons.person_add_alt_1), label: const Text('Add a barber'),
        ),
        body: StreamBuilder<List<Barber>>(
          stream: R.shopBarbers(S.uid),
          builder: (context, snap) {
            if (snap.hasError) return EmptyState(Icons.error_outline, 'Could not load barbers.\n${snap.error}');
            if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: C.gold));
            final list = snap.data!;
            if (list.isEmpty) {
              return const EmptyState(Icons.groups_outlined,
                  'Add the barbers who work at your shop – their name, photo, the cuts they\'re best at, their prices and hours. Clients book a specific barber.');
            }
            return ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 96), children: [
              Muted('${list.length} barber${list.length == 1 ? '' : 's'} · ${list.where((b) => b.listed).length} visible to clients', size: 13),
              gap8,
              ...list.map((b) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: CardBox(
                      label: 'Barber ${b.name}',
                      onTap: () => push(context, BarberSetupScreen(forShop: true, edit: b)),
                      child: Row(children: [
                        Avatar(b.name, url: b.avatarUrl, size: 48), gap12,
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(b.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Muted('${b.services.length} services · ${b.photos.length} photos${b.ratingCount > 0 ? ' · ★ ${b.rating.toStringAsFixed(1)}' : ''}', size: 12.5),
                          if (b.owesShop > 0.009) Row(children: [
                            Text('Owes the shop ${money(b.owesShop)}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: C.no)),
                            TextButton(onPressed: () async {
                              if (!await confirmDialog(context, 'Did ${b.first} pay you ${money(b.owesShop)}?', ok: 'Yes, mark as paid')) return;
                              try { await R.call('settleBarber', {'barberId': b.uid}); toast('Settled'); } catch (e) { toast('Failed: ${err(e)}'); }
                            }, child: const Text('Mark paid')),
                          ]),
                          Muted(b.linkedUid.isNotEmpty ? '🔗 Has his own login' : phoneKey(b.phone).isNotEmpty ? 'Can log in with ${b.phone}' : 'Add his number so he can log in', size: 12),
                        ])),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: !b.active ? C.line : b.listed ? const Color(0xFFDDEFD9) : C.goldSoft, borderRadius: BorderRadius.circular(20)),
                          child: Text(!b.active ? 'Off' : b.listed ? 'Visible' : 'Not visible yet', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                        ),
                        const Icon(Icons.chevron_right),
                      ]),
                    ),
                  )),
            ]);
          },
        ),
      );
}

/// What clients see: the shop with all its barbers.
class ShopPageScreen extends StatelessWidget {
  final String shopId;
  const ShopPageScreen({super.key, required this.shopId});
  Future<(Shop?, List<Barber>)> _load() async => (await R.getShop(shopId), await R.shopListedBarbers(shopId));
  @override
  Widget build(BuildContext context) => FutureBuilder<(Shop?, List<Barber>)>(
        future: _load(),
        builder: (context, snap) {
          if (snap.hasError) return Scaffold(appBar: AppBar(), body: EmptyState(Icons.error_outline, '${snap.error}'));
          if (!snap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator(color: C.gold)));
          final (shop, barbers) = snap.data!;
          if (shop == null) return Scaffold(appBar: AppBar(), body: const EmptyState(Icons.storefront_outlined, 'Shop not found'));
          final open = shop.hours.days.length == 7 ? 'Every day' : shop.hours.days.map((d) => const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][d]).join(', ');
          return Scaffold(
            appBar: AppBar(title: Text(shop.name)),
            body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
              if (shop.photos.isNotEmpty)
                SizedBox(height: 150, child: ListView(scrollDirection: Axis.horizontal, children: shop.photos.map((p) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: SizedBox(width: 200, child: PhotoTile(url: p.url, height: 150)),
                    )).toList())),
              gap12,
              Row(children: [
                Avatar(shop.name, url: shop.avatarUrl, size: 52), gap12,
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(shop.name, style: serif(22)),
                  Muted('${shop.area} · ${shop.address}', size: 13),
                ])),
              ]),
              if (shop.bio.isNotEmpty) ...[gap12, Text(shop.bio)],
              gap8,
              Muted('Open $open · ${fmtTime(shop.hours.start)} – ${fmtTime(shop.hours.end)}', size: 13),
              gap16,
              Lbl('Barbers (${barbers.length})'),
              if (barbers.isEmpty) const Muted('No barbers are taking bookings right now.'),
              ...barbers.map((b) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: CardBox(
                      label: 'Barber ${b.name}',
                      onTap: () => push(context, BarberProfileScreen(barberId: b.uid)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Avatar(b.name, url: b.avatarUrl), gap12,
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(b.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                            Muted('${b.styles.take(3).join(' · ')}${b.ratingCount > 0 ? ' · ★ ${b.rating.toStringAsFixed(1)}' : ''}', size: 12.5),
                          ])),
                          Text('from ${money(minPrice(b))}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        ]),
                        if (b.photos.isNotEmpty) ...[
                          gap8,
                          Row(children: [
                            for (var i = 0; i < 3; i++) ...[
                              if (i > 0) gap4,
                              Expanded(child: i < b.photos.length ? PhotoTile(url: b.photos[i].url, tag: b.photos[i].tag) : const SizedBox(height: 72)),
                            ],
                          ]),
                        ],
                      ]),
                    ),
                  )),
            ]),
          );
        },
      );
}
