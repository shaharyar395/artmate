import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battle/battle_service.dart';
import '../core/app_state.dart';
import '../core/catalog.dart';
import '../core/country_detect.dart';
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

class _GlobalLobbyScreenState extends State<GlobalLobbyScreen>
    with SingleTickerProviderStateMixin {
  BattleService get _svc => BattleService.instance;

  List<OnlineUser> _users = const [];
  List<LobbyMessage> _chat = const [];
  StreamSubscription? _usersSub;
  StreamSubscription? _chatSub;
  bool _connecting = true;
  int _seed = 0;
  double _zoom = 1;
  /// Empty means every country.
  String _country = '';
  bool _countriesOpen = false;
  bool _showVisibility = false;
  Offset _me = const Offset(0.38, 0.30);
  Offset _walkFrom = const Offset(0.38, 0.30);
  Offset _walkTo = const Offset(0.38, 0.30);
  late final AnimationController _walk = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 700))
    ..addListener(() {
      final t = Curves.easeInOut.transform(_walk.value);
      setState(() => _me = Offset.lerp(_walkFrom, _walkTo, t)!);
    })
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        _svc.moveInLobby(_me.dx, _me.dy);
      }
    });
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
    // Stand somewhere in the sky so other phones can see this one.
    final uid = _svc.myUid ?? '';
    final r = math.Random(uid.hashCode);
    _me = Offset(0.18 + r.nextDouble() * 0.64, 0.16 + r.nextDouble() * 0.38);
    _walkFrom = _me;
    _walkTo = _me;
    _svc.moveInLobby(_me.dx, _me.dy);
    _usersSub = _svc.watchOnline().listen((u) {
      if (mounted) setState(() => _users = u);
    }, onError: (_) {});
    _chatSub = _svc.watchGlobalChat().listen((c) {
      if (mounted) setState(() => _chat = c);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _walk.dispose();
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

  /// Tap someone: walk over and stand next to them. Tap again, once you
  /// are beside them, to invite, add, or chat.
  void _walkNear(OnlineUser u) {
    final spot = _place(u);
    final beside = Offset(
      (spot.dx + 0.11).clamp(0.06, 0.90),
      spot.dy.clamp(0.08, 0.70),
    );
    if ((_me - beside).distance < 0.07) {
      _openUser(u);
      return;
    }
    AppScope.read(context).tap();
    _walkFrom = _me;
    _walkTo = beside;
    _walk.forward(from: 0);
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
      if (_country.isEmpty) return true;
      return u.country.toUpperCase() == _country;
    }).toList();
  }

  /// Spot in 0..1. A phone that has not walked yet still gets a stable place.
  Offset _place(OnlineUser u) {
    if (u.x != null && u.y != null) return Offset(u.x!, u.y!);
    final r = math.Random(u.uid.hashCode ^ (_seed * 7919));
    return Offset(0.08 + r.nextDouble() * 0.84, 0.12 + r.nextDouble() * 0.48);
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
              Color(0xFF7EC8FF),
              Color(0xFF4DA3F5),
              Color(0xFF2B7FE0),
            ],
            stops: [0, 0.45, 1],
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
                      if (_countriesOpen)
                        Positioned(
                          top: 4,
                          left: 8,
                          child: _countryCard(_users),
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
              GestureDetector(
                onTap: () =>
                    setState(() => _countriesOpen = !_countriesOpen),
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.92),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                          _country.isEmpty ? '🌍' : _flag(_country),
                          style: const TextStyle(fontSize: 16)),
                      const SizedBox(width: 5),
                      Text(
                          _country.isEmpty
                              ? tr(context, 'filterAll')
                              : _placeName(_country),
                          style: nunito(14, weight: FontWeight.w800)),
                      const Icon(Icons.expand_more_rounded, size: 18),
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

  Widget _countryCard(List<OnlineUser> people) {
    final counts = <String, int>{};
    final names = <String, String>{};
    for (final u in people) {
      final c = u.country.toUpperCase();
      if (c.length != 2) continue;
      counts[c] = (counts[c] ?? 0) + 1;
      if (u.countryName.isNotEmpty) names[c] = u.countryName;
    }
    final codes = counts.keys.toList()..sort();
    return Material(
      color: Colors.transparent,
      child: Container(
        width: 250,
        constraints: const BoxConstraints(maxHeight: 320),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 6)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr(context, 'kidsHereNow'),
                style: nunito(13, weight: FontWeight.w800, color: AppColors.sub)),
            const SizedBox(height: 6),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  _countryRow('', people.length, selected: _country.isEmpty),
                  for (final c in codes)
                    _countryRow(c, counts[c]!,
                        selected: _country == c, name: names[c]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _placeName(String code) {
    final c = code.toUpperCase();
    for (final u in _users) {
      if (u.country == c && u.countryName.isNotEmpty) return u.countryName;
    }
    return countryNameFor(c);
  }

  Widget _countryRow(String code, int n, {required bool selected, String? name}) {
    final all = code.isEmpty;
    return InkWell(
      onTap: () => setState(() {
        _country = code;
        _countriesOpen = false;
      }),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Text(all ? '🌍' : _flag(code),
                style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                  all ? tr(context, 'filterAll') : (name ?? _placeName(code)),
                  style: nunito(14.5,
                      weight: selected ? FontWeight.w900 : FontWeight.w700)),
            ),
            Text('$n',
                style: nunito(13, weight: FontWeight.w700, color: AppColors.sub)),
          ],
        ),
      ),
    );
  }

  /// Positions come from each phone. Tap walks you over to stand beside them.
  List<Widget> _avatars(AppState app, List<OnlineUser> others, Size area) {
    final size = 50.0 * _zoom;
    final out = <Widget>[];
    Offset px(Offset n, double s) => Offset(
          (n.dx * area.width - s / 2).clamp(4, math.max(4, area.width - s - 4)),
          (n.dy * area.height * 0.72).clamp(8, math.max(8, area.height * 0.72)),
        );

    final shown = others.take((40 / _zoom).round()).toList();
    final last = _chat.isEmpty ? null : _chat.last;
    for (final u in shown) {
      final p = px(_place(u), size);
      final saying = last != null && last.uid == u.uid;
      out.add(Positioned(
        left: p.dx,
        top: p.dy,
        child: Bob(
          phase: (u.uid.hashCode % 100) / 100,
          amplitude: 4,
          child: GestureDetector(
            onTap: () => _walkNear(u),
            child: Column(
              children: [
                if (saying)
                  Container(
                    constraints: const BoxConstraints(maxWidth: 110),
                    margin: const EdgeInsets.only(bottom: 2),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(cleanChat(last.text),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: nunito(10, weight: FontWeight.w700)),
                  ),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _Bubble(
                      avatar: u.avatar,
                      size: size,
                      ring: u.status == 'idle'
                          ? const Color(0xFF7CF29A)
                          : const Color(0xFFFFC857),
                      friend: app.buddyList.any((b) => b.id == u.uid),
                    ),
                    if (u.country.length == 2)
                      Positioned(
                        right: -2,
                        bottom: -4,
                        child: Text(_flag(u.country),
                            style: TextStyle(fontSize: size * 0.36)),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ));
    }
    // Me. Walking animates this spot, then the new place is shared.
    final meSize = 62.0 * _zoom;
    final mePx = px(_me, meSize);
    out.add(Positioned(
      left: mePx.dx,
      top: mePx.dy,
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
                      if (msgs[i].country.length == 2) ...[
                        Text(_flag(msgs[i].country),
                            style: const TextStyle(fontSize: 13)),
                        const SizedBox(width: 4),
                      ],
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

String _flag(String code) {
  final c = code.toUpperCase();
  if (c.length != 2) return '🌍';
  return String.fromCharCodes(
      [c.codeUnitAt(0) + 127397, c.codeUnitAt(1) + 127397]);
}

/// Blue sky, soft clouds, a sun, and the top of the earth.
class _ScenePainter extends CustomPainter {
  const _ScenePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    void cloud(double x, double y, double s) {
      final p = Paint()..color = Colors.white.withOpacity(0.92);
      canvas.drawCircle(Offset(x, y), s, p);
      canvas.drawCircle(Offset(x + s * 0.9, y + s * 0.15), s * 0.75, p);
      canvas.drawCircle(Offset(x - s * 0.85, y + s * 0.2), s * 0.65, p);
    }

    cloud(w * 0.22, h * 0.08, 26);
    cloud(w * 0.72, h * 0.16, 22);
    cloud(w * 0.48, h * 0.42, 18);
    canvas.drawCircle(
      Offset(w * 0.86, h * 0.10),
      22,
      Paint()..color = const Color(0xFFFFE08A),
    );
    final earth = Offset(w * 0.5, h * 1.05);
    final radius = w * 0.95;
    canvas.drawCircle(earth, radius, Paint()..color = const Color(0xFF2E8BFF));
    canvas.drawCircle(
      Offset(earth.dx - w * 0.15, earth.dy - radius * 0.25),
      radius * 0.28,
      Paint()..color = const Color(0xFF7ED37A),
    );
    canvas.drawCircle(
      Offset(earth.dx + w * 0.22, earth.dy - radius * 0.18),
      radius * 0.22,
      Paint()..color = const Color(0xFF8FE08A),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
