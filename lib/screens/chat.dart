import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models.dart';
import '../repo.dart';
import '../session.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

Future<void> reportDialog(BuildContext context, {required String targetId, required String kind, String contextInfo = ''}) async {
  final reasons = ['Inappropriate messages or photos', 'Harassment', 'No-show or scam', 'Fake profile', 'Other'];
  String reason = reasons.first;
  final more = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, set) => AlertDialog(
          title: const Text('Report'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            ...reasons.map((r) => RadioListTile<String>(dense: true, value: r, groupValue: reason, title: Text(r), onChanged: (v) => set(() => reason = v!))),
            TextField(controller: more, decoration: const InputDecoration(labelText: 'Details (optional)')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Send report')),
          ],
        )),
  );
  if (ok != true) return;
  await R.report(reporterId: S.uid, targetId: targetId, kind: kind, reason: '$reason ${more.text.trim()}'.trim(), context: contextInfo);
  toast('Thanks. Our team reviews every report within 24 hours.');
}

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final asBarber = S.isPro;
    return Scaffold(
      appBar: AppBar(title: const Text('Chats')),
      body: StreamBuilder<List<ChatThread>>(
        stream: R.threads(S.uid, asBarber: asBarber),
        builder: (context, snap) {
          if (snap.hasError) return EmptyState(Icons.wifi_off, 'Could not load chats.\n${snap.error}');
          if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: C.gold));
          final list = snap.data!.where((c) => !S.blocked.contains(asBarber ? c.clientId : c.barberId)).toList();
          if (list.isEmpty) return const EmptyState(Icons.chat_bubble_outline, 'No chats yet.');
          return ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: list.map((c) {
            final name = asBarber ? c.clientName : c.barberName;
            final readAt = asBarber ? c.readBarberAt : c.readClientAt;
            final unread = c.lastFrom.isNotEmpty && c.lastFrom != S.uid && c.lastAt > readAt;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: CardBox(
                label: 'Chat with $name',
                onTap: () => push(context, ChatScreen(otherId: asBarber ? c.clientId : c.barberId, asBarber: asBarber, barberId: c.barberId)),
                child: Row(children: [
                  Avatar(name, size: 44), gap12,
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (S.isShop) Muted('with ${c.barberName}', size: 12),
                    Text(c.lastText, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: unread ? C.ink : C.muted, fontWeight: unread ? FontWeight.w600 : FontWeight.w400, fontSize: 13)),
                  ])),
                  Column(children: [
                    Text(ago(c.lastAt), style: TextStyle(fontSize: 12, color: unread ? C.gold : C.muted)),
                    if (unread) Container(margin: const EdgeInsets.only(top: 4), width: 9, height: 9, decoration: const BoxDecoration(color: C.gold, shape: BoxShape.circle)),
                  ]),
                ]),
              ),
            );
          }).toList());
        },
      ),
    );
  }
}

class ChatScreen extends StatefulWidget {
  final String otherId;
  final bool asBarber;
  /// the barber profile this chat is about (needed when a shop owner chats for one of his barbers)
  final String? barberId;
  const ChatScreen({super.key, required this.otherId, required this.asBarber, this.barberId});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final String me = S.uid;
  late final String clientId = widget.asBarber ? widget.otherId : me;
  late final String barberId = widget.asBarber ? (widget.barberId ?? me) : widget.otherId;
  late final String tid = R.threadId(clientId, barberId);
  String otherName = '';
  bool ready = false, sending = false;
  final input = TextEditingController();
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    init();
  }

  Future<void> init() async {
    final t = await R.getThread(tid);
    if (widget.asBarber) {
      otherName = t?.clientName ?? 'Client';
    } else {
      otherName = t?.barberName ?? (await R.getBarber(barberId))?.name ?? 'Barber';
    }
    if (t == null) {
      final bd = await R.getBarber(barberId);
      await R.ensureThread(tid, {
        'clientId': clientId, 'barberId': barberId, 'ownerId': bd?.ownerId ?? barberId, if ((bd?.linkedUid ?? '').isNotEmpty) 'barberUid': bd!.linkedUid,
        'clientName': widget.asBarber ? 'Client' : S.name,
        'barberName': bd?.name ?? (widget.asBarber ? S.proName : otherName),
      });
    }
    R.markThreadRead(tid, asBarber: widget.asBarber);
    if (mounted) setState(() => ready = true);
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty) return;
    input.clear();
    try {
      await R.sendMessage(tid, me, text: text);
    } catch (e) {
      toast('Message not sent: ${err(e)}');
    }
  }

  Future<void> photo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1200, imageQuality: 80);
    if (x == null) return;
    setState(() => sending = true);
    try {
      final url = await R.uploadImage('u/$me/chat_${tid}_${R.now}.jpg', await x.readAsBytes());
      await R.sendMessage(tid, me, imageUrl: url);
    } catch (e) {
      toast('Could not send the photo: ${err(e)}');
    }
    if (mounted) setState(() => sending = false);
  }

  Future<void> menu() async {
    final blocked = S.blocked.contains(widget.otherId);
    final c = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.flag_outlined), title: const Text('Report'), onTap: () => Navigator.pop(c, 'report')),
        ListTile(leading: const Icon(Icons.block), title: Text(blocked ? 'Unblock' : 'Block'), onTap: () => Navigator.pop(c, 'block')),
      ])),
    );
    if (!mounted || c == null) return;
    if (c == 'report') return reportDialog(context, targetId: widget.otherId, kind: 'chat', contextInfo: tid);
    if (blocked) {
      await R.unblock(me, widget.otherId);
    } else if (await confirmDialog(context, 'Block $otherName? You won\'t get their messages.', ok: 'Block', danger: true)) {
      await R.block(me, widget.otherId);
    }
    await S.reload();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    R.markThreadRead(tid, asBarber: widget.asBarber);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final blocked = S.blocked.contains(widget.otherId);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [Avatar(otherName, size: 36), gap8, Expanded(child: Text(otherName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis))]),
        actions: [IconButton(tooltip: 'Report or block', onPressed: menu, icon: const Icon(Icons.more_vert))],
      ),
      body: !ready
          ? const Center(child: CircularProgressIndicator(color: C.gold))
          : Column(children: [
              Container(
                margin: const EdgeInsets.fromLTRB(16, 4, 16, 4), padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(12)),
                child: const Row(children: [Icon(Icons.lock_outline, size: 16), gap8,
                  Expanded(child: Text('Phone numbers stay private. Keep chats and bookings in Halla2.', style: TextStyle(fontSize: 12.5)))]),
              ),
              Expanded(
                child: StreamBuilder<List<Msg>>(
                  stream: R.messages(tid),
                  builder: (context, snap) {
                    if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: C.gold));
                    final msgs = snap.data!.where((m) => m.from == me || !blocked).toList();
                    if (msgs.isEmpty) {
                      return Center(child: Padding(padding: const EdgeInsets.all(24),
                          child: Muted(widget.asBarber ? 'Say hi to your client.' : 'Ask a question or send a reference photo of the cut you want.', align: TextAlign.center)));
                    }
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
                    });
                    return ListView.builder(
                      controller: scroll, padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), itemCount: msgs.length,
                      itemBuilder: (_, i) {
                        final m = msgs[i];
                        final mine = m.from == me;
                        return Align(
                          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
                                if (m.imageUrl.isNotEmpty)
                                  ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.network(m.imageUrl, height: 220, fit: BoxFit.cover)),
                                if (m.text.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: mine ? C.ink : C.card,
                                      border: mine ? null : Border.all(color: C.line),
                                      borderRadius: BorderRadius.only(
                                          topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
                                          bottomLeft: Radius.circular(mine ? 16 : 4), bottomRight: Radius.circular(mine ? 4 : 16)),
                                    ),
                                    child: Text(m.text, style: TextStyle(color: mine ? Colors.white : C.ink, fontSize: 14.5)),
                                  ),
                                Padding(padding: const EdgeInsets.only(top: 3), child: Text(ago(m.at), style: const TextStyle(fontSize: 11, color: C.muted))),
                              ]),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              if (blocked)
                Padding(padding: const EdgeInsets.all(12), child: Muted('You blocked $otherName. Unblock from the ⋮ menu to chat.'))
              else
                Container(
                  decoration: const BoxDecoration(color: C.card, border: Border(top: BorderSide(color: C.line))),
                  padding: EdgeInsets.fromLTRB(10, 8, 10, 8 + MediaQuery.of(context).padding.bottom),
                  child: Row(children: [
                    IconButton.filledTonal(tooltip: 'Send a photo', onPressed: sending ? null : photo, icon: const Icon(Icons.photo_camera_outlined)),
                    gap8,
                    Expanded(child: TextField(controller: input, textInputAction: TextInputAction.send, onSubmitted: (_) => send(),
                        decoration: InputDecoration(labelText: 'Message ${otherName.split(' ').first}', isDense: true,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(22))))),
                    gap8,
                    IconButton.filled(tooltip: 'Send', onPressed: send, style: IconButton.styleFrom(backgroundColor: C.ink, foregroundColor: C.goldLight), icon: const Icon(Icons.send, size: 18)),
                  ]),
                ),
            ]),
    );
  }
}
