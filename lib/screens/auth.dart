import 'package:flutter/material.dart';
import '../config.dart';
import '../repo.dart';
import '../session.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    Widget point(IconData i, String t) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(children: [
            Container(width: 32, height: 32, decoration: BoxDecoration(color: C.dark2, borderRadius: BorderRadius.circular(10)),
                child: Icon(i, size: 16, color: C.goldLight)),
            gap12, Expanded(child: Text(t, style: const TextStyle(color: Color(0xFFEDE6DA), fontSize: 14))),
          ]),
        );
    return Scaffold(
      backgroundColor: C.ink,
      body: Stack(children: [
        Positioned(right: 28, top: 0, child: Container(width: 14, height: 280,
            decoration: const BoxDecoration(borderRadius: BorderRadius.vertical(bottom: Radius.circular(7)),
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment(0.2, -0.8), tileMode: TileMode.repeated,
                    colors: [Color(0xFFC9A96E), Color(0xFFC9A96E), C.bg, C.bg, Color(0xFF3A3530), Color(0xFF3A3530), C.bg, C.bg],
                    stops: [0, .25, .25, .5, .5, .75, .75, 1])))),
        SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 56, 56, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    const Icon(Icons.content_cut, color: C.goldLight, size: 32), gap8,
                    Text('Halla2', style: serif(42, color: Colors.white)), gap8,
                    const Padding(padding: EdgeInsets.only(bottom: 10),
                        child: Text('FOR HIM', style: TextStyle(color: C.goldLight, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 3))),
                  ]),
                  gap16,
                  Text('Meet your barber\nbefore you book.', style: serif(32, w: FontWeight.w600, color: Colors.white)),
                  gap12,
                  const Text('See their work, chat with them, then choose. In the shop or at your door.',
                      style: TextStyle(color: Color(0xFFCBBFA9), fontSize: 15)),
                  gap24,
                  point(Icons.star_outline, 'Matched to your style, budget and area'),
                  point(Icons.chat_bubble_outline, 'Chat and send a photo before you book'),
                  point(Icons.verified_user_outlined, 'Verified barbers, at the shop or at home'),
                ]),
              ),
            ),
            Container(
              decoration: const BoxDecoration(color: C.bg, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                FilledButton(onPressed: () => push(context, const PhoneScreen()), child: const Text('Get started')),
                gap8,
                TextButton(onPressed: () => push(context, const PhoneScreen(wantBarber: true)),
                    child: const Text('Barber or barber shop? Join Halla2', style: TextStyle(color: C.gold, decoration: TextDecoration.underline))),
                gap4,
                const Muted('By continuing you agree to the Terms and Privacy Policy.', size: 11.5, align: TextAlign.center),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

String? wantRole;

class PhoneScreen extends StatefulWidget {
  final bool wantBarber;
  const PhoneScreen({super.key, this.wantBarber = false});
  @override
  State<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends State<PhoneScreen> {
  final phone = TextEditingController(), pin = TextEditingController(), pin2 = TextEditingController();
  /// 0 = number, 1 = enter PIN (existing account), 2 = create PIN (new account)
  int step = 0;
  bool busy = false;
  String full = '';

  @override
  void initState() {
    super.initState();
    wantRole = widget.wantBarber ? 'barber' : 'client';
  }

  Future<void> next() async {
    var d = phone.text.replaceAll(RegExp(r'\D'), '');
    d = d.replaceFirst(RegExp(r'^961'), '').replaceFirst(RegExp(r'^0'), '');
    if (d.length < 7 || d.length > 8) return toast('Enter a valid Lebanese number');
    full = '${K.country}$d';
    setState(() => busy = true);
    try {
      final exists = await R.phoneExists(full);
      setState(() { step = exists ? 1 : 2; busy = false; pin.clear(); pin2.clear(); });
    } catch (e) {
      setState(() => busy = false);
      toast('Could not continue: ${err(e)}');
    }
  }

  Future<void> done() async {
    final p = pin.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(p)) return toast('Enter 6 digits');
    if (step == 2 && pin2.text.trim() != p) return toast('The two PINs don\'t match');
    setState(() => busy = true);
    try {
      if (step == 1) { await R.signInPin(full, p); } else { await R.registerPin(full, p); }
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      setState(() => busy = false);
      toast(err(e));
    }
  }

  Widget pinField(TextEditingController c, String label, {bool focus = false, VoidCallback? onDone}) => TextField(
      controller: c, keyboardType: TextInputType.number, maxLength: 6, autofocus: focus, obscureText: true,
      textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, letterSpacing: 10),
      decoration: InputDecoration(labelText: label, counterText: ''), onSubmitted: (_) => onDone?.call());

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(step == 0 ? 'Your phone number' : step == 1 ? 'Enter your PIN' : 'Create your PIN')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          if (step == 0) ...[
            const Muted('Sign in with your mobile number. Your number is only shared with your barber once a booking is confirmed.', size: 14),
            gap16,
            Row(children: [
              Container(height: 54, padding: const EdgeInsets.symmetric(horizontal: 14), alignment: Alignment.center,
                  decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line2)),
                  child: const Text(K.country, style: TextStyle(fontWeight: FontWeight.w600))),
              gap8,
              Expanded(child: TextField(controller: phone, keyboardType: TextInputType.phone, autofocus: true,
                  decoration: const InputDecoration(labelText: 'Mobile number', hintText: '71 234 567'), onSubmitted: (_) => next())),
            ]),
            gap16,
            FilledButton(onPressed: busy ? null : next, child: Text(busy ? 'Checking…' : 'Continue')),
          ] else ...[
            Muted(step == 1 ? 'Welcome back! Enter the 6-digit PIN of $full.' : 'New here? Choose a 6-digit PIN for $full. You\'ll use it to sign in.', size: 14),
            gap16,
            pinField(pin, step == 1 ? 'PIN' : 'New 6-digit PIN', focus: true, onDone: step == 1 ? done : null),
            if (step == 2) ...[gap12, pinField(pin2, 'Repeat the PIN', onDone: done)],
            gap16,
            FilledButton(onPressed: busy ? null : done, child: Text(busy ? 'Please wait…' : step == 1 ? 'Sign in' : 'Create account')),
            TextButton(onPressed: () => setState(() { step = 0; pin.clear(); pin2.clear(); }), child: const Text('Change number')),
            if (step == 1)
              TextButton(onPressed: () => openUrl('https://wa.me/${K.supportWhatsApp}?text=${Uri.encodeComponent('Hi Halla2, I forgot my PIN for $full')}'),
                  child: const Text('Forgot your PIN? Message us on WhatsApp')),
          ],
        ]),
      );
}

class RoleScreen extends StatefulWidget {
  const RoleScreen({super.key});
  @override
  State<RoleScreen> createState() => _RoleScreenState();
}

class _RoleScreenState extends State<RoleScreen> {
  final name = TextEditingController();
  String role = wantRole ?? 'client';
  bool busy = false, agree = false;

  Future<void> save() async {
    final n = name.text.trim();
    if (n.length < 2) return toast('Please enter your name');
    if (!agree) return toast('Please accept the Terms and Privacy Policy');
    setState(() => busy = true);
    try {
      await R.createUser(S.uid, {'name': n, 'role': role, 'phone': S.user!.phoneNumber ?? '', 'createdAt': R.now, 'blocked': []});
      await S.reload();
    } catch (e) {
      setState(() => busy = false);
      toast('Could not save: ${err(e)}');
    }
  }

  Widget choice(String value, IconData icon, String title, String sub) {
    final on = role == value;
    return Semantics(
      button: true, selected: on, excludeSemantics: true, label: title,
      child: GestureDetector(
        onTap: () => setState(() => role = value),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: on ? C.goldSoft : C.card, borderRadius: BorderRadius.circular(16),
              border: Border.all(color: on ? C.gold : C.line2, width: on ? 2 : 1)),
          child: Row(children: [
            Icon(icon, color: C.gold), gap12,
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), Muted(sub),
            ])),
            if (on) const Icon(Icons.check_circle, color: C.gold),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Welcome to Halla2'), automaticallyImplyLeading: false,
            actions: [TextButton(onPressed: R.signOut, child: const Text('Log out'))]),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          TextField(controller: name, textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Your name', hintText: 'First name and last name')),
          gap16,
          const Lbl('I\'m here to…'),
          choice('client', Icons.content_cut, 'Get a haircut', 'Find and book a barber'),
          choice('barber', Icons.person_pin_outlined, 'I\'m a barber', 'Get clients, manage your bookings'),
          choice('shop', Icons.storefront_outlined, 'I own a barber shop', 'Add your barbers, manage the whole shop'),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading,
            value: agree, onChanged: (v) => setState(() => agree = v ?? false),
            title: const Text('I accept the Terms and Privacy Policy', style: TextStyle(fontSize: 14)),
          ),
          Row(children: [
            TextButton(onPressed: () => openUrl(K.termsUrl), child: const Text('Terms')),
            TextButton(onPressed: () => openUrl(K.privacyUrl), child: const Text('Privacy Policy')),
          ]),
          gap8,
          FilledButton(onPressed: busy ? null : save, child: Text(busy ? 'Saving…' : 'Continue')),
        ]),
      );
}
