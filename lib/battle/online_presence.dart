import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/catalog.dart';
import '../core/dt_catalog.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../screens/battle/battle_game_screen.dart';
import '../screens/dt/dt_game_screen.dart';
import '../widgets/common.dart';
import 'battle_service.dart';
import 'match_link.dart';

/// Keeps this phone visible to other players, and joins a match when another
/// phone's search picks it — even if this phone is on a different page.
class OnlinePlayers extends StatefulWidget {
  const OnlinePlayers({
    super.key,
    required this.navigatorKey,
    required this.child,
  });
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<OnlinePlayers> createState() => _OnlinePlayersState();
}

class _OnlinePlayersState extends State<OnlinePlayers>
    with WidgetsBindingObserver {
  Timer? _pulse;
  StreamSubscription? _invites;
  StreamSubscription<bool>? _net;
  bool _restoring = false;
  bool _joining = false;
  bool _foreground = true;
  String _codeSent = '';
  bool? _visibleSent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pulse = Timer.periodic(const Duration(seconds: 8), (_) => _beat());
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _beat();
      if (mounted) await _restoreMatch();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulse?.cancel();
    _invites?.cancel();
    _net?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _beat().whenComplete(() {
      if (_foreground) _restoreMatch();
    });
  }

  Future<void> _beat() async {
    if (!mounted) return;
    final app = AppScope.read(context);
    if (!app.onboarded) return;
    await ensureBattleOnline();
    if (!BattleService.instance.isOnline) return;
    await BattleService.instance.pulseOnline(
      name: app.username,
      avatar: app.avatarIndex,
      foreground: _foreground,
    );
    final svc = BattleService.instance;
    if (_visibleSent != app.visibleInLobby) {
      _visibleSent = app.visibleInLobby;
      await svc.setLobbyVisible(app.visibleInLobby);
    }
    final codeKey = '${app.friendCode}|${app.username}|${app.avatarIndex}';
    if (_codeSent != codeKey && app.friendCode.isNotEmpty) {
      _codeSent = codeKey;
      await svc.registerFriendCode(
          app.friendCode, app.username, app.avatarIndex);
    }
    _invites ??= svc.watchInvite().listen(_onInvite);
    _net ??= svc.watchConnected().listen((up) {
      if (up && _foreground) _restoreMatch();
    });
  }

  /// Opens the match again when this phone still has an active room.
  Future<void> _restoreMatch() async {
    if (_restoring || _joining || MatchLink.screenOpen || !mounted) return;
    _restoring = true;
    try {
      final saved = await MatchLink.load();
      if (saved == null || !mounted || MatchLink.screenOpen) return;
      await ensureBattleOnline();
      if (!BattleService.instance.isOnline) return;
      final snap = await BattleService.instance.readRoom(saved.roomId);
      if (!mounted || MatchLink.screenOpen) return;
      final nav = widget.navigatorKey.currentState;
      final ctx = nav?.overlay?.context;
      if (snap.fate == 'opponent_left') {
        await MatchLink.clear();
        if (ctx != null && ctx.mounted) await showOpponentLeftDialog(ctx);
        return;
      }
      if (snap.fate != 'active' || snap.match == null) {
        if (snap.fate == 'closed') await MatchLink.clear();
        return;
      }
      if (nav == null) return;
      final info = snap.match!;
      MatchLink.screenOpen = true;
      final route = saved.mode == 'battle'
          ? fadeRoute(BattleGameScreen(match: info, restore: true))
          : fadeRoute(DtGameScreen(
              template: dtTemplateById(info.templateId),
              presetMatch: info,
              withFriend: saved.withFriend,
              restore: true,
            ));
      await nav.push(route);
    } finally {
      _restoring = false;
    }
  }

  /// A friend asked this phone to draw together in their private room.
  Future<void> _onFriendInvite(Map<String, dynamic> invite) async {
    final code = '${invite['code'] ?? ''}';
    final tpl = '${invite['tpl'] ?? ''}';
    final from = '${invite['from'] ?? ''}';
    final avatar = (invite['fromAvatar'] as num?)?.toInt() ?? 0;
    await BattleService.instance.clearInvite();
    final nav = widget.navigatorKey.currentState;
    final ctx = nav?.overlay?.context;
    if (code.isEmpty || nav == null || ctx == null || !ctx.mounted) return;
    _joining = true;
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (dctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Column(children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
                color: AppColors.chipBg, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Emoji(kAvatars[avatar % kAvatars.length], size: 40),
          ),
          const SizedBox(height: 10),
          Text(tr(dctx, 'inviteFrom', {'name': from}),
              textAlign: TextAlign.center,
              style: nunito(18, weight: FontWeight.w900)),
        ]),
        content: Text(tr(dctx, 'inviteBody'),
            textAlign: TextAlign.center,
            style: nunito(14, weight: FontWeight.w600, color: AppColors.sub)),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dctx, false),
              child: Text(tr(dctx, 'decline'),
                  style: nunito(15,
                      weight: FontWeight.w800, color: AppColors.sub))),
          ElevatedButton(
              onPressed: () => Navigator.pop(dctx, true),
              child: Text(tr(dctx, 'accept'))),
        ],
      ),
    );
    if (ok == true && mounted) {
      await nav.push(fadeRoute(DtGameScreen(
        template: dtTemplateById(tpl),
        joinCode: code,
      )));
    }
    _joining = false;
  }

  Future<void> _onInvite(Map<String, dynamic>? invite) async {
    if (invite == null || _joining || !mounted) return;
    final ts = (invite['ts'] as num?)?.toInt() ?? 0;
    if (BattleService.instance.now() - ts > 20000) return;
    if (invite['type'] == 'friend') {
      final app = AppScope.read(context);
      if (!app.onboarded) return;
      await _onFriendInvite(invite);
      return;
    }
    final queue = '${invite['queue'] ?? ''}';
    final mode = '${invite['mode'] ?? ''}';
    final size = (invite['size'] as num?)?.toInt() ?? 2;
    final tpl = '${invite['tpl'] ?? ''}';
    if (queue.isEmpty || queue.startsWith('dt_code_')) return;
    final app = AppScope.read(context);
    if (!app.onboarded) return;
    _joining = true;
    await BattleService.instance.clearInvite();
    await BattleService.instance.holdOnline('busy');
    final info = await BattleService.instance.findMatch(
      size: size,
      templateId: tpl,
      name: app.username,
      avatar: app.avatarIndex,
      queue: queue,
      joinOnly: true,
      fillBots: false,
      waitMs: BattleService.publicSearchMs,
    );
    if (!mounted) return;
    final nav = widget.navigatorKey.currentState;
    if (info != null && info.players.any((p) => p.bot)) {
      await BattleService.instance.leave(info.roomId, info.mySeat);
    }
    if (info == null || nav == null || info.players.any((p) => p.bot)) {
      _joining = false;
      await BattleService.instance.releaseOnline();
      return;
    }
    final route = mode == 'dt'
        ? fadeRoute(DtGameScreen(
            template: dtTemplateById(info.templateId),
            presetMatch: info,
            quick: true,
          ))
        : fadeRoute(BattleGameScreen(match: info));
    await nav.push(route);
    _joining = false;
    if (mounted) await BattleService.instance.releaseOnline();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
