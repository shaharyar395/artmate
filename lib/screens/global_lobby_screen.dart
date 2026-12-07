import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/battle_service.dart';
import '../core/app_state.dart';
import '../core/catalog.dart';
import '../core/dt_catalog.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../dt/dt_session.dart' show cleanChat;
import '../widgets/anim.dart';
import '../widgets/avatar.dart';
import '../widgets/common.dart';
import 'dt/dt_lobby_screen.dart';

/// Global Lobby: everyone with the app open floats over a sunset scene.
/// Tap someone to invite them to draw, add them as a friend, or say hi.
class GlobalLobbyScreen extends StatefulWidget {
  const GlobalLobbyScreen({super.key});

  @override
  State<GlobalLobbyScreen> createState() => _GlobalLobbyScreenState();
}

enum _Filter { all, free, friends }

class _GlobalLobbyScreenState extends State<GlobalLobbyScreen> {
  BattleService get _svc => BattleService.instance;

  List<OnlineUser> _users = const [];
  List<LobbyMessage> _chat = const [];
  StreamSubscription? _usersSub;
  StreamSubscription? _chatSub;
  bool _connecting = true;
  int _seed = 0;
  double _zoom = 1;
  _Filter _filter = _Filter.all;
  bool _showVisibility = false;
  bool _emojis = false;
  int _lastSent = 0;
  Timer? _hideVis;
  final TextEditingController _input = TextEditingController();
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _connect();
  }

  Future<void> _connect() async {
    await ensureBattleOnline();
    if (!mounted) return;
    setState(() => _connecting = false);
    if (!_svc.isOnline) return;
    _usersSub = _svc.watchOnline().listen((u) {
      if (mounted) setState(() => _users = u);
    }, onError: (_) {});
    _chatSub = _svc.watchGlobalChat().listen((c) {
      if (mounted) setState(() => _chat = c);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _usersSub?.cancel();
    _chatSub?.cancel();
    _hideVis?.cancel();
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ actions
  Future<void> _send() async {
    final app = AppScope.read(context);
    final text = cleanChat(_input.text);
    if (text.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastSent < 2500) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          duration: const Duration(milliseconds: 1200),
          content: Text(tr(context, 'slowDown'))));
      return;
    }
    _lastSent = now;
    _input.clear();
    setState(() => _emojis = false);
    await _svc.sendGlobalChat(app.username, app.avatarIndex, text);
  }

  void _toggleVisible(bool v) {
    final app = AppScope.read(context);
    app.setVisibleInLobby(v);
    _svc.setLobbyVisible(v);
  }

  void _tapMe() {
    setState(() => _showVisibility = !_showVisibility);
    _hideVis?.cancel();
    if (_showVisibility) {
      _hideVis = Timer(const Duration(seconds: 5), () {
        if (mounted) setState(() => _showVisibility = false);
      });
    }
  }

  void _invite(OnlineUser u) {
    final t = kDtTemplates[math.Random().nextInt(kDtTemplates.length)];
    Navigator.of(context).push(fadeRoute(
        DtLobbyScreen(template: t, inviteUid: u.uid, inviteName: u.name)));
  }

  void _openUser(OnlineUser u) {
    final app = AppScope.read(context);
    app.tap();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _UserSheet(
        user: u,
        isFriend: app.buddyList.any((b) => b.id == u.uid),
        onInvite: () {
          Navigator.pop(ctx);
          _invite(u);
        },
        onProfile: () {
          Navigator.pop(ctx);
          _showProfile(u);
        },
        onAdd: () {
          app.addBuddy(u.uid, u.name, u.avatar);
          Navigator.pop(ctx);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(tr(context, 'friendAdded', {'name': u.name}))));
        },
        onChat: app.messagesOff
            ? null
            : () {
                Navigator.pop(ctx);
                _input.text = '@${u.name} ';
                _input.selection =
                    TextSelection.collapsed(offset: _input.text.length);
                _focus.requestFocus();
              },
      ),
    );
  }

  void _showProfile(OnlineUser u) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Bubble(avatar: u.avatar, size: 90, ring: AppColors.teal),
            const SizedBox(height: 10),
            Text(u.name, style: nunito(20, weight: FontWeight.w900)),
            const SizedBox(height: 6),
            _StatusChip(status: u.status),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr(ctx, 'ok'))),
        ],
      ),
    );
  }

  List<OnlineUser> _visible(AppState app) {
    final me = _svc.myUid;
    return _users.where((u) {
      if (u.uid == me) return false;
      return switch (_filter) {
        _Filter.free => u.status == 'idle',
        _Filter.friends => app.buddyList.any((b) => b.id == u.uid),
        _Filter.all => true,
      };
    }).toList();
  }

  // ------------------------------------------------------------ build
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final others = _visible(app);
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.lobbySkyTop,
              AppColors.lobbySkyMid,
              AppColors.lobbySkyLow,
            ],
            stops: [0, 0.55, 1],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _header(app),
              Expanded(
                child: LayoutBuilder(builder: (context, c) {
                  return Stack(
                    children: [
                      const Positioned.fill(
                          child: CustomPaint(painter: _ScenePainter())),
                      ..._avatars(app, others, c.biggest),
                      if (_showVisibility)
                        Positioned(
                          top: 16,
                          left: 0,
                          right: 0,
                          child: Center(child: _visibilityPill(app)),
                        ),
                      if (_connecting)
                        const Center(
                            child:
                                CircularProgressIndicator(color: Colors.white))
                      else if (!_svc.isOnline)
                        Center(
                          child: _notice(tr(context, 'needInternet')),
                        )
                      else if (others.isEmpty)
                        Positioned(
                          top: c.maxHeight * 0.30,
                          left: 30,
                          right: 30,
                          child: Center(
                              child: _notice(tr(context, 'lobbyEmpty'))),
                        ),
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 6,
                        child: app.messagesOff
                            ? _notice(tr(context, 'chatOffNote'))
                            : _chatStream(),
                      ),
                    ],
                  );
                }),
              ),
              if (_emojis && !app.messagesOff) _emojiRow(),
              if (!app.messagesOff) _inputBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(AppState app) {
    Widget round(IconData icon, VoidCallback onTap) => Pressable(
          onTap: onTap,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.22),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 21),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Column(
        children: [
          Row(
            children: [
              round(Icons.arrow_back_rounded, () => Navigator.pop(context)),
              Expanded(
                child: Center(
                  child: Text(tr(context, 'globalLobby'),
                      style: nunito(21,
                          weight: FontWeight.w900, color: Colors.white)),
                ),
              ),
              round(
                  app.music
                      ? Icons.volume_up_rounded
                      : Icons.volume_off_rounded,
                  () => app.setMusic(!app.music)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              PopupMenuButton<_Filter>(
                onSelected: (f) => setState(() => _filter = f),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                itemBuilder: (ctx) => [
                  for (final f in _Filter.values)
                    PopupMenuItem(
                      value: f,
                      child: Text(tr(ctx, _filterKey(f)),
                          style: nunito(15,
                              weight: f == _filter
                                  ? FontWeight.w900
                                  : FontWeight.w600)),
                    ),
                ],
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.22),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.public_rounded,
                          color: Colors.white, size: 18),
                      const SizedBox(width: 5),
                      Text(tr(context, _filterKey(_filter)),
                          style: nunito(14,
                              weight: FontWeight.w800, color: Colors.white)),
                      const Icon(Icons.expand_more_rounded,
                          color: Colors.white, size: 18),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text('${_visible(app).length + 1} ${tr(context, 'onlineNow')}',
                  style: nunito(13,
                      weight: FontWeight.w700, color: Colors.white70)),
              const Spacer(),
              round(
                  _zoom > 1.1 ? Icons.zoom_out_rounded : Icons.zoom_in_rounded,
                  () => setState(() => _zoom = _zoom > 1.1 ? 0.8 : _zoom + 0.3)),
              const SizedBox(width: 8),
              round(Icons.shuffle_rounded, () => setState(() => _seed++)),
            ],
          ),
        ],
      ),
    );
  }

  static String _filterKey(_Filter f) => switch (f) {
        _Filter.all => 'filterAll',
        _Filter.free => 'filterFree',
        _Filter.friends => 'filterFriends',
      };

  /// Positions are stable per person (from their id), so avatars don't jump
  /// when the list refreshes; Shuffle changes the seed.
  List<Widget> _avatars(AppState app, List<OnlineUser> others, Size area) {
    final size = 50.0 * _zoom;
    final top = 60.0;
    final usableH = math.max(60.0, area.height * 0.58 - top);
    final out = <Widget>[];
    Offset spot(String id, int i) {
      final r = math.Random(id.hashCode ^ (_seed * 7919) ^ i);
      return Offset(
        8 + r.nextDouble() * math.max(1, area.width - size - 16),
        top + r.nextDouble() * usableH,
      );
    }

    final shown = others.take((40 / _zoom).round()).toList();
    for (var i = 0; i < shown.length; i++) {
      final u = shown[i];
      final p = spot(u.uid, 0);
      out.add(Positioned(
        left: p.dx,
        top: p.dy,
        child: Bob(
          phase: (u.uid.hashCode % 100) / 100,
          amplitude: 4,
          child: GestureDetector(
            onTap: () => _openUser(u),
            child: _Bubble(
              avatar: u.avatar,
              size: size,
              ring: u.status == 'idle'
                  ? const Color(0xFF7CF29A)
                  : const Color(0xFFFFC857),
              friend: app.buddyList.any((b) => b.id == u.uid),
            ),
          ),
        ),
      ));
    }
    // Me, a bit bigger, near the top-left third.
    final meSize = 62.0 * _zoom;
    out.add(Positioned(
      left: area.width * 0.30 - meSize / 2,
      top: top - 8,
      child: GestureDetector(
        onTap: _tapMe,
        child: Opacity(
          opacity: app.visibleInLobby ? 1 : 0.55,
          child: Column(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                    tr(context,
                        app.visibleInLobby ? 'othersSee' : 'hiddenTag'),
                    style: nunito(9.5,
                        weight: FontWeight.w800, color: AppColors.sub)),
              ),
              const SizedBox(height: 2),
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.coin, width: 3),
                ),
                child: MyAvatar(size: meSize, showFrame: false),
              ),
              Transform.translate(
                offset: const Offset(0, -8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                  decoration: BoxDecoration(
                    color: AppColors.coin,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(tr(context, 'youTag'),
                      style: nunito(11,
                          weight: FontWeight.w900, color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    ));
    return out;
  }

  Widget _visibilityPill(AppState app) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(color: Color(0x33000000), blurRadius: 10),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
              app.visibleInLobby
                  ? Icons.visibility_rounded
                  : Icons.visibility_off_rounded,
              size: 18,
              color: AppColors.sub),
          const SizedBox(width: 6),
          Text(tr(context, 'othersCanSeeMe'),
              style: nunito(14, weight: FontWeight.w800)),
          Switch(
            value: app.visibleInLobby,
            activeColor: Colors.white,
            activeTrackColor: AppColors.switchGreen,
            onChanged: _toggleVisible,
          ),
        ],
      ),
    );
  }

  Widget _notice(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.22),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(text,
            textAlign: TextAlign.center,
            style:
                nunito(13.5, weight: FontWeight.w700, color: Colors.white)),
      );

  Widget _chatStream() {
    final msgs = _chat.length > 6 ? _chat.sublist(_chat.length - 6) : _chat;
    return IgnorePointer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < msgs.length; i++)
            Opacity(
              opacity: (0.45 + 0.55 * (i + 1) / msgs.length).clamp(0.0, 1.0),
              child: Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(4, 3, 12, 3),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Bubble(avatar: msgs[i].avatar, size: 24),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(
                                text: '${msgs[i].name}  ',
                                style: nunito(13,
                                    weight: FontWeight.w900,
                                    color: const Color(0xFFFFE08A))),
                            TextSpan(
                                text: cleanChat(msgs[i].text),
                                style: nunito(13,
                                    weight: FontWeight.w700,
                                    color: Colors.white)),
                          ]),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _emojiRow() {
    const list = ['👋', '😊', '😂', '🥰', '🎨', '✏️', '👍', '🔥', '⭐', '🎉'];
    return Container(
      height: 46,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(23),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          for (final e in list)
            GestureDetector(
              onTap: () {
                _input.text = '${_input.text}$e';
                _input.selection =
                    TextSelection.collapsed(offset: _input.text.length);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Center(child: Emoji(e, size: 26)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _inputBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: Container(
        height: 48,
        padding: const EdgeInsets.only(left: 16, right: 4),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.95),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _input,
                focusNode: _focus,
                maxLength: 80,
                enabled: _svc.isOnline,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                style: nunito(15, weight: FontWeight.w600),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  counterText: '',
                  hintText: tr(context, 'sayHello'),
                  hintStyle: nunito(14.5,
                      weight: FontWeight.w600, color: AppColors.navIdle),
                ),
              ),
            ),
            IconButton(
              onPressed: () => setState(() => _emojis = !_emojis),
              icon: const Emoji('😊', size: 22),
            ),
            Pressable(
              onTap: _send,
              child: Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                    color: AppColors.blue, shape: BoxShape.circle),
                child: const Icon(Icons.send_rounded,
                    color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ================================================================ widgets
class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.avatar,
    required this.size,
    this.ring = Colors.white,
    this.friend = false,
  });
  final int avatar;
  final double size;
  final Color ring;
  final bool friend;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: ring, width: math.max(2, size * 0.06)),
              boxShadow: const [
                BoxShadow(color: Color(0x33000000), blurRadius: 6),
              ],
            ),
            alignment: Alignment.center,
            child: Emoji(kAvatars[avatar % kAvatars.length], size: size * 0.6),
          ),
          if (friend)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: size * 0.34,
                height: size * 0.34,
                decoration: const BoxDecoration(
                    color: AppColors.coral, shape: BoxShape.circle),
                child: Icon(Icons.favorite_rounded,
                    color: Colors.white, size: size * 0.2),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final free = status == 'idle';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: free ? AppColors.tealSoft : AppColors.coinSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(tr(context, free ? 'statusFree' : 'statusBusy'),
          style: nunito(12.5,
              weight: FontWeight.w800,
              color: free ? AppColors.teal : const Color(0xFFE09A00))),
    );
  }
}

class _UserSheet extends StatelessWidget {
  const _UserSheet({
    required this.user,
    required this.isFriend,
    required this.onInvite,
    required this.onProfile,
    required this.onAdd,
    required this.onChat,
  });
  final OnlineUser user;
  final bool isFriend;
  final VoidCallback onInvite;
  final VoidCallback onProfile;
  final VoidCallback onAdd;
  final VoidCallback? onChat;

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, String label, Color color, VoidCallback? onTap,
            {bool done = false}) =>
        Expanded(
          child: Opacity(
            opacity: onTap == null ? 0.45 : 1,
            child: Pressable(
              onTap: onTap ?? () {},
              child: Container(
                height: 76,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(done ? Icons.check_circle_rounded : icon,
                        color: color, size: 26),
                    const SizedBox(height: 4),
                    Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: nunito(12.5,
                            weight: FontWeight.w800, color: AppColors.ink)),
                  ],
                ),
              ),
            ),
          ),
        );
    final free = user.status == 'idle';
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _Bubble(avatar: user.avatar, size: 58, ring: AppColors.teal),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: nunito(20, weight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      _StatusChip(status: user.status),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: AppColors.sub),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: Opacity(
                opacity: free ? 1 : 0.5,
                child: Pressable(
                  onTap: free ? onInvite : () {},
                  child: Container(
                    height: 50,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [Color(0xFF3A9BFD), Color(0xFF14B8A6)]),
                      borderRadius: BorderRadius.circular(25),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Emoji('🎨', size: 20),
                        const SizedBox(width: 8),
                        Text(tr(context, 'inviteToDraw'),
                            style: nunito(16,
                                weight: FontWeight.w900,
                                color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                tile(Icons.person_rounded, tr(context, 'viewProfile'),
                    AppColors.coral, onProfile),
                const SizedBox(width: 10),
                tile(
                    Icons.person_add_alt_1_rounded,
                    tr(context, isFriend ? 'alreadyFriend' : 'addFriend'),
                    AppColors.blue,
                    isFriend ? null : onAdd,
                    done: isFriend),
                const SizedBox(width: 10),
                tile(Icons.chat_bubble_rounded, tr(context, 'chatBtn'),
                    AppColors.teal, onChat),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Bunting flags across the top and two rolling hills at the bottom.
class _ScenePainter extends CustomPainter {
  const _ScenePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Soft sun.
    canvas.drawCircle(
        Offset(w * 0.78, h * 0.55),
        w * 0.22,
        Paint()
          ..shader = const RadialGradient(colors: [
            Color(0x66FFF3C4),
            Color(0x00FFF3C4),
          ]).createShader(Rect.fromCircle(
              center: Offset(w * 0.78, h * 0.55), radius: w * 0.22)));
    // Bunting.
    const flags = [
      Color(0xFFFF7A59),
      Color(0xFFFFC93C),
      Color(0xFF14B8A6),
      Color(0xFFFFFFFF),
      Color(0xFF7CC6FF),
    ];
    final line = Paint()
      ..color = Colors.white70
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    for (var row = 0; row < 2; row++) {
      final y0 = 18.0 + row * 20;
      final sag = 18.0 - row * 6;
      double yAt(double x) =>
          y0 + math.sin(math.pi * x / w) * sag;
      final path = Path()..moveTo(0, yAt(0));
      for (var x = 0.0; x <= w; x += 8) {
        path.lineTo(x, yAt(x));
      }
      canvas.drawPath(path, line);
      const step = 26.0;
      var i = row * 2;
      for (var x = 10.0 + row * 13; x < w - 6; x += step) {
        final y = yAt(x);
        final p = Path()
          ..moveTo(x - 7, y)
          ..lineTo(x + 7, y)
          ..lineTo(x, y + 14)
          ..close();
        canvas.drawPath(p, Paint()..color = flags[i++ % flags.length]);
      }
    }
    // Hills.
    final back = Path()
      ..moveTo(0, h * 0.70)
      ..quadraticBezierTo(w * 0.25, h * 0.60, w * 0.55, h * 0.68)
      ..quadraticBezierTo(w * 0.85, h * 0.75, w, h * 0.64)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(back, Paint()..color = const Color(0xFF2E7FD1));
    final front = Path()
      ..moveTo(0, h * 0.80)
      ..quadraticBezierTo(w * 0.35, h * 0.70, w * 0.70, h * 0.79)
      ..quadraticBezierTo(w * 0.88, h * 0.84, w, h * 0.78)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(front, Paint()..color = const Color(0xFF1F5FBF));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
