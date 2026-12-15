import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'theme.dart';
import 'util.dart';

const gap4 = SizedBox(height: 4, width: 4);
const gap8 = SizedBox(height: 8, width: 8);
const gap12 = SizedBox(height: 12, width: 12);
const gap16 = SizedBox(height: 16, width: 16);
const gap24 = SizedBox(height: 24, width: 24);

const _avColors = [Color(0xFF141414), Color(0xFF3A3530), Color(0xFF8C6B36), Color(0xFF4A453E), Color(0xFF5E4A2E)];

String initials(String name) {
  final p = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).map((w) => w[0].toUpperCase()).join();
  return p.isEmpty ? '?' : p;
}

class Avatar extends StatelessWidget {
  final String name, url;
  final double size;
  const Avatar(this.name, {super.key, this.url = '', this.size = 48});
  @override
  Widget build(BuildContext context) {
    final bg = _avColors[name.codeUnits.fold<int>(0, (a, c) => a + c) % _avColors.length];
    return ClipOval(
      child: SizedBox(
        width: size, height: size,
        child: url.isNotEmpty
            ? Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: bg))
            : Container(color: bg, alignment: Alignment.center,
                child: Text(initials(name), style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: size * 0.34))),
      ),
    );
  }
}

class Tag extends StatelessWidget {
  final String text;
  final Color bg, fg;
  final Color? border;
  const Tag(this.text, {super.key, this.bg = C.card, this.fg = C.ink, this.border = C.line2});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14), border: border == null ? null : Border.all(color: border!)),
        child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: fg)),
      );
}

class StatusChip extends StatelessWidget {
  final String status;
  final bool forBarber;
  const StatusChip(this.status, {super.key, this.forBarber = false});
  @override
  Widget build(BuildContext context) {
    final label = (forBarber ? barberStatusLabel[status] : null) ?? statusLabel[status] ?? status;
    final (bg, fg) = switch (status) {
      'accepted' => (C.okBg, C.ok),
      'requested' => (C.goldSoft, const Color(0xFF6B5226)),
      'on_way' => (C.ink, C.goldLight),
      'declined' || 'cancelled' || 'expired' => (C.noBg, C.no),
      _ => (C.soft, C.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: fg)),
    );
  }
}

class CardBox extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color color;
  final Color? border;
  final String? label;
  const CardBox({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.onTap, this.color = C.card, this.border = C.line, this.label});
  @override
  Widget build(BuildContext context) {
    final box = Material(
      color: color,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: border == null ? BorderSide.none : BorderSide(color: border!)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
    if (onTap == null) return box;
    return Semantics(button: true, label: label, child: box);
  }
}

class PhotoTile extends StatelessWidget {
  final String url, tag;
  final double height;
  const PhotoTile({super.key, required this.url, this.tag = '', this.height = 72});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: height,
          child: Stack(fit: StackFit.expand, children: [
            url.isEmpty ? Container(color: const Color(0xFFCFC8BB)) : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: const Color(0xFFCFC8BB))),
            if (tag.isNotEmpty)
              Positioned(left: 5, bottom: 5, child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: const Color(0xB8141414), borderRadius: BorderRadius.circular(6)),
                child: Text(tag, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w600)))),
          ]),
        ),
      );
}

class Lbl extends StatelessWidget {
  final String text;
  const Lbl(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 8), child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)));
}

class Muted extends StatelessWidget {
  final String text;
  final double size;
  final TextAlign? align;
  const Muted(this.text, {super.key, this.size = 13, this.align});
  @override
  Widget build(BuildContext context) => Text(text, textAlign: align, style: TextStyle(color: C.muted, fontSize: size));
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;
  const EmptyState(this.icon, this.text, {super.key, this.action});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
        child: Column(children: [
          Icon(icon, size: 30, color: C.muted), gap12, Muted(text, size: 14, align: TextAlign.center),
          if (action != null) ...[gap16, action!],
        ]),
      );
}

class Row2 extends StatelessWidget {
  final String a, b;
  final bool bold, muted;
  const Row2(this.a, this.b, {super.key, this.bold = false, this.muted = false});
  @override
  Widget build(BuildContext context) {
    final st = TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w400, color: muted ? C.muted : C.ink);
    return Padding(padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [Expanded(child: Text(a, style: st)), Text(b, style: st)]));
  }
}

class Mini extends StatelessWidget {
  final String label, value;
  const Mini(this.label, this.value, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: C.muted, fontSize: 12.5)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      );
}

class BottomBar extends StatelessWidget {
  final Widget child;
  const BottomBar({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(color: C.card, border: Border(top: BorderSide(color: C.line))),
        padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.of(context).padding.bottom),
        child: child,
      );
}

void toast(String msg) {
  final ctx = messengerKey.currentState;
  ctx?.hideCurrentSnackBar();
  ctx?.showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 3)));
}

final messengerKey = GlobalKey<ScaffoldMessengerState>();

Future<bool> confirmDialog(BuildContext context, String message, {String ok = 'Yes', String cancel = 'Keep it', bool danger = false}) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: C.bg,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(message, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
          gap16,
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(c, false), child: Text(cancel))),
            gap8,
            Expanded(child: FilledButton(
                style: danger ? FilledButton.styleFrom(backgroundColor: C.no, foregroundColor: Colors.white) : null,
                onPressed: () => Navigator.pop(c, true), child: Text(ok))),
          ]),
        ]),
      ),
    ),
  );
  return r == true;
}

Future<void> openUrl(String url) async {
  final u = Uri.parse(url);
  if (!await launchUrl(u, mode: LaunchMode.externalApplication)) toast('Could not open $url');
}

Future<void> push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

String err(Object e) {
  final s0 = e.toString();
  final mm = RegExp(r'(?:Postgrest|Auth\w*)Exception\(message: (.*?)(?:, (?:code|statusCode|details):|\)$)').firstMatch(s0);
  final s = mm != null ? mm.group(1)! : s0;
  return s.replaceAll(RegExp(r'^\[[^\]]+\]\s*'), '').replaceAll('Exception: ', '');
}
