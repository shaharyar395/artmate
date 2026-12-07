import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/daily.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../lobby_screen.dart';

/// One challenge row.
class _Task {
  const _Task({
    required this.id,
    required this.emoji,
    required this.title,
    required this.sub,
    required this.reward,
    required this.progress,
    required this.goal,
    required this.goTab,
    this.auto = false,
  });
  final String id;
  final String emoji;
  final String title;
  final String sub;
  final int reward;
  final int progress;
  final int goal;
  final int goTab;

  /// Paid automatically (e.g. +10 for every finished drawing).
  final bool auto;
}

/// Challenges tab: coins, a countdown to the daily reset, and Today /
/// Big goals lists that pay coins.
class ChallengeTab extends StatefulWidget {
  const ChallengeTab({super.key});

  @override
  State<ChallengeTab> createState() => _ChallengeTabState();
}

class _ChallengeTabState extends State<ChallengeTab> {
  int _section = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || LobbyScreen.tab.value != 3) return;
      final s = AppScope.read(context);
      s.refreshDay();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  List<_Task> _today(AppState s) => [
        _Task(
          id: 'day_draw',
          emoji: '✏️',
          title: tr(context, 'chFinishDrawing'),
          sub: tr(context, 'chFinishDrawingSub'),
          reward: 10,
          progress: s.todayDrawings,
          goal: 0,
          goTab: 2,
          auto: true,
        ),
        _Task(
          id: 'day_friend_draw',
          emoji: '🤝',
          title: tr(context, 'chDrawFriend'),
          sub: tr(context, 'chDrawFriendSub'),
          reward: 50,
          progress: s.todayFriendDraws,
          goal: 1,
          goTab: 0,
        ),
        _Task(
          id: 'day_add_friend',
          emoji: '👋',
          title: tr(context, 'chAddFriend'),
          sub: tr(context, 'chAddFriendSub'),
          reward: 50,
          progress: s.todayFriendsAdded,
          goal: 1,
          goTab: 1,
        ),
        _Task(
          id: 'day_share',
          emoji: '📤',
          title: tr(context, 'chShare'),
          sub: tr(context, 'chShareSub'),
          reward: 50,
          progress: s.todayShares,
          goal: 1,
          goTab: 2,
        ),
      ];

  List<_Task> _big(AppState s) => [
        _Task(
          id: 'big_draw_10',
          emoji: '🎨',
          title: tr(context, 'bgDrawings', {'n': '10'}),
          sub: tr(context, 'bgDrawingsSub'),
          reward: 200,
          progress: s.lessons,
          goal: 10,
          goTab: 2,
        ),
        _Task(
          id: 'big_draw_50',
          emoji: '🖼️',
          title: tr(context, 'bgDrawings', {'n': '50'}),
          sub: tr(context, 'bgDrawingsSub'),
          reward: 1000,
          progress: s.lessons,
          goal: 50,
          goTab: 2,
        ),
        _Task(
          id: 'big_friend_5',
          emoji: '👯',
          title: tr(context, 'bgFriendDraws', {'n': '5'}),
          sub: tr(context, 'chDrawFriendSub'),
          reward: 300,
          progress: s.totalFriendDraws,
          goal: 5,
          goTab: 0,
        ),
        _Task(
          id: 'big_streak_7',
          emoji: '🔥',
          title: tr(context, 'bgStreak', {'n': '7'}),
          sub: tr(context, 'bgStreakSub'),
          reward: 500,
          progress: s.streakDays,
          goal: 7,
          goTab: 2,
        ),
        _Task(
          id: 'big_buddies_5',
          emoji: '💛',
          title: tr(context, 'bgBuddies', {'n': '5'}),
          sub: tr(context, 'chAddFriendSub'),
          reward: 300,
          progress: s.buddyList.length,
          goal: 5,
          goTab: 1,
        ),
        _Task(
          id: 'big_share_5',
          emoji: '🌟',
          title: tr(context, 'bgShares', {'n': '5'}),
          sub: tr(context, 'chShareSub'),
          reward: 200,
          progress: s.totalShares,
          goal: 5,
          goTab: 2,
        ),
        _Task(
          id: 'big_friend_streak_7',
          emoji: '📅',
          title: tr(context, 'bgFriendStreak', {'n': '7'}),
          sub: tr(context, 'bgFriendStreakSub'),
          reward: 2000,
          progress: s.liveFriendStreak,
          goal: 7,
          goTab: 0,
        ),
        _Task(
          id: 'big_gifts_100',
          emoji: '🎁',
          title: tr(context, 'bgGifts', {'n': '100'}),
          sub: tr(context, 'bgGiftsSub'),
          reward: 3000,
          progress: s.giftedPlayers.length,
          goal: 100,
          goTab: 0,
        ),
        _Task(
          id: 'big_bring_friend',
          emoji: '💌',
          title: tr(context, 'bgBring'),
          sub: tr(context, 'bgBringSub'),
          reward: 1000,
          progress: s.codeFriends,
          goal: 1,
          goTab: 1,
        ),
      ];

  void _coinsInfo() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(tr(ctx, 'coinsInfoTitle'),
            style: nunito(19, weight: FontWeight.w900)),
        content: Text(tr(ctx, 'coinsInfoBody'),
            style: nunito(14.5, weight: FontWeight.w600, color: AppColors.sub)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr(ctx, 'ok'))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final tasks = _section == 0 ? _today(s) : _big(s);
    return Container(
      color: AppColors.pageBg,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              16, 10, 16, 24 + LobbyScreen.navSpace),
          children: [
            Row(
              children: [
                const SizedBox(width: 80),
                Expanded(
                  child: Center(
                    child: Text(tr(context, 'challenges'),
                        style: nunito(22, weight: FontWeight.w900)),
                  ),
                ),
                Container(
                  width: 80,
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.refresh_rounded,
                            size: 14, color: AppColors.sub),
                        const SizedBox(width: 3),
                        Text(hhmmss(untilMidnight()),
                            style: nunito(12,
                                weight: FontWeight.w800,
                                color: AppColors.sub)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // ------------------------------------------------ coins
            Container(
              padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFC93C), Color(0xFFFF9F1C)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x33FF9F1C),
                      blurRadius: 12,
                      offset: Offset(0, 5)),
                ],
              ),
              child: Row(
                children: [
                  const Emoji('💰', size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr(context, 'yourCoins'),
                            style: nunito(13,
                                weight: FontWeight.w700,
                                color: Colors.white)),
                        Text(_fmt(s.coins),
                            style: nunito(30,
                                weight: FontWeight.w900,
                                color: Colors.white)),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _coinsInfo,
                    icon: const Icon(Icons.info_outline_rounded,
                        color: Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // ------------------------------------------------ tabs
            Row(
              children: [
                for (var i = 0; i < 2; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        s.tap();
                        setState(() => _section = i);
                      },
                      child: Column(
                        children: [
                          Text(tr(context, i == 0 ? 'todayTab' : 'bigGoals'),
                              style: nunito(16,
                                  weight: FontWeight.w900,
                                  color: i == _section
                                      ? AppColors.ink
                                      : AppColors.navIdle)),
                          const SizedBox(height: 6),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            height: 4,
                            width: i == _section ? 48 : 0,
                            decoration: BoxDecoration(
                              color: AppColors.coin,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            for (final t in tasks) ...[
              _TaskCard(
                task: t,
                claimed: s.isClaimed(t.id),
                onGo: () => LobbyScreen.tab.value = t.goTab,
                onClaim: () {
                  s.tap();
                  s.claim(t.id, t.reward);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      duration: const Duration(milliseconds: 1400),
                      content: Text(tr(context, 'gotCoins',
                          {'n': '${t.reward}'}))));
                },
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  static String _fmt(int n) {
    final s = n.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.claimed,
    required this.onGo,
    required this.onClaim,
  });
  final _Task task;
  final bool claimed;
  final VoidCallback onGo;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final done = !task.auto && task.progress >= task.goal;
    final shown = task.auto ? task.progress : task.progress.clamp(0, task.goal);
    Widget action;
    if (claimed) {
      action = const Icon(Icons.check_circle_rounded,
          color: AppColors.switchGreen, size: 34);
    } else if (done) {
      action = Pressable(
        onTap: onClaim,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.coin,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(color: Color(0xFFE09A00), offset: Offset(0, 3)),
            ],
          ),
          child: Text(tr(context, 'claim'),
              style:
                  nunito(14, weight: FontWeight.w900, color: Colors.white)),
        ),
      );
    } else {
      action = Pressable(
        onTap: onGo,
        child: Container(
          width: 40,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.chipBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.arrow_forward_rounded,
              color: AppColors.blue, size: 22),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: done && !claimed
                ? const Color(0xFFFFD66B)
                : AppColors.border,
            width: done && !claimed ? 1.6 : 1),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.coinSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Emoji(task.emoji, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title,
                    style: nunito(15.5, weight: FontWeight.w900)),
                Text(task.sub,
                    style: nunito(12.5,
                        weight: FontWeight.w600, color: AppColors.sub)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Emoji('💰', size: 14),
                    const SizedBox(width: 3),
                    Text(
                        task.auto
                            ? tr(context, 'coinsEach', {'n': '${task.reward}'})
                            : '+${task.reward}',
                        style: nunito(13,
                            weight: FontWeight.w900,
                            color: const Color(0xFFE09A00))),
                  ],
                ),
                if (!task.auto) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: task.goal == 0 ? 0 : shown / task.goal,
                            minHeight: 6,
                            backgroundColor: AppColors.border,
                            valueColor: const AlwaysStoppedAnimation(
                                AppColors.teal),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('$shown/${task.goal}',
                          style: nunito(12,
                              weight: FontWeight.w800,
                              color: AppColors.sub)),
                    ],
                  ),
                ] else
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                        tr(context, 'todayCount', {'n': '${task.progress}'}),
                        style: nunito(12,
                            weight: FontWeight.w700,
                            color: AppColors.teal)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          action,
        ],
      ),
    );
  }
}
