import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../battle/battle_service.dart';
import '../../core/app_state.dart';
import '../../core/catalog.dart';
import '../../core/dt_catalog.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../widgets/anim.dart';
import '../../widgets/common.dart';
import '../dt/dt_lobby_screen.dart';
import '../global_lobby_screen.dart';
import '../lobby_screen.dart';

/// Friends tab: header, Friends / Messages / History, search by name or
/// friend code, Create Room, and an invite-a-friend empty state.
class FriendTab extends StatefulWidget {
  const FriendTab({super.key});

  @override
  State<FriendTab> createState() => _FriendTabState();
}

class _FriendTabState extends State<FriendTab> {
  int _section = 0; // 0 friends, 1 messages, 2 history
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _createRoom({String? uid, String? name}) {
    final t = kDtTemplates[math.Random().nextInt(kDtTemplates.length)];
    Navigator.of(context).push(fadeRoute(
        DtLobbyScreen(template: t, inviteUid: uid, inviteName: name)));
  }

  void _shareInvite() {
    final s = AppScope.read(context);
    Share.share(tr(context, 'shareFriendCode', {'code': s.friendCode}));
  }

  Future<void> _addFriend() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _AddFriendSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Container(
      color: AppColors.pageBg,
      child: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: _FriendHeader()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: _Segmented(
                labels: [
                  tr(context, 'friendsTab'),
                  tr(context, 'messagesTab'),
                  tr(context, 'historyTab'),
                ],
                index: _section,
                onChanged: (i) {
                  s.tap();
                  setState(() => _section = i);
                },
              ),
            ),
          ),
          ..._sectionSlivers(s),
          const SliverToBoxAdapter(
              child: SizedBox(height: 24 + LobbyScreen.navSpace)),
        ],
      ),
    );
  }

  List<Widget> _sectionSlivers(AppState s) {
    switch (_section) {
      case 1:
        return [
          SliverToBoxAdapter(
            child: _EmptyState(
              emoji: '💬',
              title: tr(context, 'noMessages'),
              body: tr(context, 'noMessagesBody'),
              button: tr(context, 'openGlobal'),
              icon: Icons.public_rounded,
              onTap: () => Navigator.of(context)
                  .push(slideRoute(const GlobalLobbyScreen())),
            ),
          ),
        ];
      case 2:
        final history = [...s.buddyList]
          ..sort((a, b) => b.lastDrawn.compareTo(a.lastDrawn));
        if (history.isEmpty) {
          return [
            SliverToBoxAdapter(
              child: _EmptyState(
                emoji: '🖍️',
                title: tr(context, 'noHistory'),
                body: tr(context, 'noHistoryBody'),
                button: tr(context, 'createRoom'),
                icon: Icons.add_rounded,
                onTap: _createRoom,
              ),
            ),
          ];
        }
        return [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            sliver: SliverList.separated(
              itemCount: history.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) => _BuddyRow(
                buddy: history[i],
                showTime: true,
                onDraw: history[i].id.startsWith('bot_')
                    ? null
                    : () => _createRoom(uid: history[i].id, name: history[i].name),
              ),
            ),
          ),
        ];
      default:
        final q = _search.text.trim().toLowerCase();
        final list = s.buddyList
            .where((b) => q.isEmpty || b.name.toLowerCase().contains(q))
            .toList();
        return [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(23),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        style: nunito(15, weight: FontWeight.w600),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          prefixIcon: const Icon(Icons.search_rounded,
                              color: AppColors.navIdle),
                          hintText: tr(context, 'searchFriend'),
                          hintStyle: nunito(14,
                              weight: FontWeight.w600,
                              color: AppColors.navIdle),
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Pressable(
                    onTap: _addFriend,
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: const BoxDecoration(
                          color: AppColors.tealSoft, shape: BoxShape.circle),
                      child: const Icon(Icons.person_add_alt_1_rounded,
                          color: AppColors.teal),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: _CreateRoomCard(onTap: _createRoom),
            ),
          ),
          if (list.isEmpty)
            SliverToBoxAdapter(
              child: _EmptyState(
                emoji: '🤝',
                title: tr(context, 'inviteFriendTitle'),
                body: tr(context, 'inviteFriendBody'),
                button: tr(context, 'shareBtn'),
                icon: Icons.ios_share_rounded,
                onTap: _shareInvite,
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              sliver: SliverList.separated(
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _BuddyRow(
                  buddy: list[i],
                  onDraw: list[i].id.startsWith('bot_')
                      ? null
                      : () =>
                          _createRoom(uid: list[i].id, name: list[i].name),
                ),
              ),
            ),
        ];
    }
  }
}

// ================================================================ widgets
class _FriendHeader extends StatelessWidget {
  const _FriendHeader();

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    const spots = [
      (0.10, 0.30, 46.0, 0),
      (0.30, 0.62, 38.0, 5),
      (0.72, 0.24, 44.0, 9),
      (0.88, 0.60, 36.0, 14),
      (0.55, 0.70, 30.0, 18),
    ];
    return Container(
      height: 170 + top,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF14B8A6), Color(0xFF3A9BFD)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: LayoutBuilder(builder: (context, c) {
        return Stack(
          children: [
            for (final (x, y, size, avatar) in spots)
              Positioned(
                left: c.maxWidth * x - size / 2,
                top: top + 10 + (150 - size) * y,
                child: Bob(
                  phase: x,
                  amplitude: 5,
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white70, width: 2),
                    ),
                    alignment: Alignment.center,
                    child: Emoji(kAvatars[avatar % kAvatars.length],
                        size: size * 0.62),
                  ),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              top: top + 54,
              child: Column(
                children: [
                  OutlinedText(tr(context, 'friendsTitle'),
                      size: 30,
                      fill: Colors.white,
                      stroke: const Color(0xFF0E7C8C),
                      strokeWidth: 5),
                  const SizedBox(height: 4),
                  Text(tr(context, 'friendsSub'),
                      style: nunito(13.5,
                          weight: FontWeight.w700, color: Colors.white)),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented(
      {required this.labels, required this.index, required this.onChanged});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: i == index ? AppColors.teal : Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  alignment: Alignment.center,
                  child: Text(labels[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: nunito(14,
                          weight: FontWeight.w800,
                          color: i == index ? Colors.white : AppColors.sub)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CreateRoomCard extends StatelessWidget {
  const _CreateRoomCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            colors: [Color(0xFFFF8A5B), Color(0xFFFFB347)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: const [
            BoxShadow(
                color: Color(0x33FF7A59), blurRadius: 12, offset: Offset(0, 5)),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.25),
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: const Emoji('🎨', size: 32),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr(context, 'createRoom'),
                      style: nunito(18,
                          weight: FontWeight.w900, color: Colors.white)),
                  Text(tr(context, 'createRoomSub'),
                      style: nunito(13,
                          weight: FontWeight.w600, color: Colors.white)),
                ],
              ),
            ),
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                  color: Colors.white, shape: BoxShape.circle),
              child: const Icon(Icons.add_rounded,
                  color: AppColors.coral, size: 26),
            ),
          ],
        ),
      ),
    );
  }
}

class _BuddyRow extends StatelessWidget {
  const _BuddyRow({required this.buddy, this.onDraw, this.showTime = false});
  final Buddy buddy;
  final VoidCallback? onDraw;
  final bool showTime;

  String _ago(BuildContext context) {
    final d = DateTime.now()
        .difference(DateTime.fromMillisecondsSinceEpoch(buddy.lastDrawn));
    if (d.inMinutes < 60) {
      return tr(context, 'agoMin', {'n': '${math.max(1, d.inMinutes)}'});
    }
    if (d.inHours < 24) return tr(context, 'agoHour', {'n': '${d.inHours}'});
    return tr(context, 'agoDay', {'n': '${d.inDays}'});
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
                color: AppColors.chipBg, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Emoji(kAvatars[buddy.avatar % kAvatars.length], size: 30),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(buddy.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: nunito(16, weight: FontWeight.w800)),
                Text(
                    showTime
                        ? tr(context, 'drewWhen', {'when': _ago(context)})
                        : tr(context, 'drawingBuddy'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: nunito(12.5,
                        weight: FontWeight.w600, color: AppColors.sub)),
              ],
            ),
          ),
          if (onDraw != null)
            Pressable(
              onTap: onDraw!,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.blue,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(tr(context, 'inviteDraw'),
                    style: nunito(13.5,
                        weight: FontWeight.w800, color: Colors.white)),
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.emoji,
    required this.title,
    required this.body,
    required this.button,
    required this.icon,
    required this.onTap,
  });
  final String emoji;
  final String title;
  final String body;
  final String button;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 28, 32, 0),
      child: Column(
        children: [
          Bob(
            child: Container(
              width: 96,
              height: 96,
              decoration: const BoxDecoration(
                color: AppColors.coralSoft,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Emoji(emoji, size: 50),
            ),
          ),
          const SizedBox(height: 14),
          Text(title,
              textAlign: TextAlign.center,
              style: nunito(18, weight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(body,
              textAlign: TextAlign.center,
              style: nunito(14, weight: FontWeight.w600, color: AppColors.sub)),
          const SizedBox(height: 14),
          Pressable(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.blue,
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [
                  BoxShadow(color: AppColors.blueDark, offset: Offset(0, 3)),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: Colors.white, size: 18),
                  const SizedBox(width: 6),
                  Text(button,
                      style: nunito(15,
                          weight: FontWeight.w800, color: Colors.white)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows my friend code (copy / share) and adds a friend by their code.
class _AddFriendSheet extends StatefulWidget {
  const _AddFriendSheet();

  @override
  State<_AddFriendSheet> createState() => _AddFriendSheetState();
}

class _AddFriendSheetState extends State<_AddFriendSheet> {
  final TextEditingController _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final code = _code.text.trim().toUpperCase();
    final s = AppScope.read(context);
    if (code.length != 6) {
      setState(() => _error = tr(context, 'codeInvalid'));
      return;
    }
    if (code == s.friendCode) {
      setState(() => _error = tr(context, 'codeIsYours'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    await ensureBattleOnline();
    final found = await BattleService.instance.lookupFriendCode(code);
    if (!mounted) return;
    if (found == null) {
      setState(() {
        _busy = false;
        _error = tr(context, BattleService.instance.isOnline
            ? 'codeNotFound'
            : 'needInternet');
      });
      return;
    }
    final isNew = !s.buddyList.any((b) => b.id == found.$1);
    s.addBuddy(found.$1, found.$2, found.$3);
    if (isNew) s.noteCodeFriend();
    final messenger = ScaffoldMessenger.of(context);
    final msg = tr(context, 'friendAdded', {'name': found.$2});
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 14),
              Text(tr(context, 'addFriend'),
                  textAlign: TextAlign.center,
                  style: nunito(20, weight: FontWeight.w900)),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                decoration: BoxDecoration(
                  color: AppColors.tealSoft,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr(context, 'yourCode'),
                              style: nunito(12.5,
                                  weight: FontWeight.w700,
                                  color: AppColors.sub)),
                          Text(s.friendCode,
                              style: nunito(24,
                                  weight: FontWeight.w900,
                                  color: AppColors.teal)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy_rounded,
                          color: AppColors.teal),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: s.friendCode));
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            duration: const Duration(milliseconds: 1200),
                            content: Text(tr(context, 'copied'))));
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.ios_share_rounded,
                          color: AppColors.teal),
                      onPressed: () {
                        Share.share(tr(context, 'shareFriendCode',
                            {'code': s.friendCode}));
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(tr(context, 'enterFriendCode'),
                  style: nunito(14, weight: FontWeight.w800)),
              const SizedBox(height: 8),
              TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                maxLength: 6,
                style: nunito(20,
                    weight: FontWeight.w900, color: AppColors.ink),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: 'ABC123',
                  errorText: _error,
                  filled: true,
                  fillColor: AppColors.pageBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
                onSubmitted: (_) => _add(),
              ),
              const SizedBox(height: 14),
              _busy
                  ? const Center(
                      child: Padding(
                      padding: EdgeInsets.all(10),
                      child: CircularProgressIndicator(),
                    ))
                  : PrimaryButton(
                      label: tr(context, 'addFriend'),
                      onPressed: _add,
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
