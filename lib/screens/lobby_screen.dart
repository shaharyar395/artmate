import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../ads/ads.dart';
import '../core/app_state.dart';
import '../core/catalog.dart';
import '../core/sound.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../widgets/avatar.dart';
import '../widgets/common.dart';
import 'draw_together_screen.dart';
import 'tabs/challenge_tab.dart';
import 'tabs/friend_tab.dart';
import 'tabs/learn_tab.dart';

/// The main page after onboarding: four tabs (Home, Friends, Learn,
/// Challenges) with a bottom bar. Home is the Draw Together picture grid.
class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});

  /// Which tab is showing; other pages set this to switch tabs.
  static final ValueNotifier<int> tab = ValueNotifier(0);

  /// Space the floating tab bar takes at the bottom of every tab page.
  static const double navSpace = 86;

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  @override
  void initState() {
    super.initState();
    LobbyScreen.tab.value = 0;
    // Background music begins when the Lobby shows.
    Sound.instance.startMusic();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _askNotifications();
      Ads.showAppOpen();
    });
  }

  Future<void> _askNotifications() async {
    final s = AppScope.read(context);
    if (s.askedNotifications) {
      await _showFrameGift();
      return;
    }
    s.markAskedNotifications();
    await Future.delayed(const Duration(milliseconds: 600));
    await Permission.notification.request();
    await _showFrameGift();
  }

  /// "You got a new frame!" (from the onboarding welcome gift), once.
  Future<void> _showFrameGift() async {
    if (!mounted) return;
    final s = AppScope.read(context);
    if (!s.frameGiftPending) return;
    s.markFrameGiftSeen();
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 44),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr(ctx, 'gotFrame'),
                  style: nunito(16,
                      weight: FontWeight.w700, color: AppColors.sub)),
              const SizedBox(height: 14),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.3, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.elasticOut,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: FramedAvatar(
                  size: 110,
                  emoji: kAvatars[s.avatarIndex % kAvatars.length],
                  photoPath: s.avatarPhotoPath,
                  frame: 'leaf',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(s.username,
                        overflow: TextOverflow.ellipsis,
                        style: nunito(20, weight: FontWeight.w900)),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.verified_rounded,
                      size: 18, color: AppColors.selectBlue),
                ],
              ),
              const SizedBox(height: 6),
              Text(tr(ctx, 'wearFrame'),
                  textAlign: TextAlign.center,
                  style: nunito(14,
                      weight: FontWeight.w500, color: AppColors.sub)),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(tr(ctx, 'notNow'),
                          style: nunito(16,
                              weight: FontWeight.w700, color: AppColors.sub)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.selectBlue,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22)),
                      ),
                      onPressed: () {
                        s.tap();
                        s.setFrame('leaf');
                        Navigator.pop(ctx);
                      },
                      child: Text(tr(ctx, 'useBtn'),
                          style: nunito(16,
                              weight: FontWeight.w800, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context); // rebuild on language change
    return ValueListenableBuilder<int>(
      valueListenable: LobbyScreen.tab,
      builder: (context, tab, _) => Scaffold(
        backgroundColor: AppColors.pageBg,
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: IndexedStack(
                        index: tab,
                        children: const [
                          DrawTogetherScreen(home: true),
                          FriendTab(),
                          LearnTab(),
                          ChallengeTab(),
                        ],
                      ),
                    ),
                    // Floating tab bar over the page.
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 10,
                      child: _BottomNav(
                        index: tab,
                        onTap: (i) {
                          AppScope.read(context).tap();
                          LobbyScreen.tab.value = i;
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const Center(child: AdBanner()),
            ],
          ),
        ),
      ),
    );
  }
}

/// Home · Friends · Learn · Challenges.
class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.home_rounded, 'tabHome', AppColors.blue),
      (Icons.people_alt_rounded, 'tabFriend', AppColors.teal),
      (Icons.draw_rounded, 'tabLearn', AppColors.coral),
      (Icons.emoji_events_rounded, 'tabChallenge', AppColors.coin),
    ];
    return Container(
      decoration: BoxDecoration(
        color: AppColors.navBg,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0xFFE6EEF8)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x261B2B4B), blurRadius: 18, offset: Offset(0, 6)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutBack,
                          width: i == index ? 52 : 36,
                          height: 30,
                          decoration: BoxDecoration(
                            color: i == index
                                ? items[i].$3.withOpacity(0.16)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          alignment: Alignment.center,
                          child: Icon(items[i].$1,
                              size: 24,
                              color: i == index
                                  ? items[i].$3
                                  : AppColors.navIdle),
                        ),
                        const SizedBox(height: 2),
                        Text(tr(context, items[i].$2),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: nunito(11.5,
                                weight: i == index
                                    ? FontWeight.w900
                                    : FontWeight.w700,
                                color: i == index
                                    ? AppColors.ink
                                    : AppColors.navIdle)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ModeBanner extends StatelessWidget {
  const ModeBanner({
    required this.asset,
    required this.title,
    required this.colors,
    required this.border,
    required this.art,
    required this.onTap,
    this.live = false,
    this.showDrawNow = false,
  });

  final String asset;
  final String title;
  final List<Color> colors;
  final Color border;
  final Widget art;
  final VoidCallback onTap;
  final bool live;
  final bool showDrawNow;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      pressedScale: 0.94,
      child: Container(
        height: 170,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: border, width: 4),
          gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight),
          boxShadow: [
            BoxShadow(
                color: border.withOpacity(0.55),
                offset: const Offset(0, 5),
                blurRadius: 0),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: ArtSlot(
            asset: asset,
            fit: BoxFit.cover,
            fallback: Stack(
              children: [
                Positioned(right: 8, top: 10, bottom: 6, child: art),
                Positioned(
                  left: 20,
                  top: 0,
                  bottom: 0,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OutlinedText(title,
                          size: 30,
                          height: 0.95,
                          strokeWidth: 6,
                          stroke: const Color(0xFF1D4FA6)),
                      if (showDrawNow) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2F80E6),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: const Color(0xFFBFE0FF), width: 1.5),
                          ),
                          child: Text('DRAW NOW',
                              style: display(17, color: Colors.white)),
                        ),
                      ],
                    ],
                  ),
                ),
                if (live)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4C2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(
                                color: Color(0xFFFF3B30),
                                shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 5),
                          Text('LIVE',
                              style: display(15,
                                  color: const Color(0xFFFF3B30))),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class EmojiCluster extends StatelessWidget {
  const EmojiCluster(this.emojis);
  final List<String> emojis;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(left: 0, bottom: 0, child: Emoji(emojis[0], size: 56)),
          Positioned(right: 30, bottom: 4, child: Emoji(emojis[1], size: 76)),
          Positioned(right: 0, top: 18, child: Emoji(emojis[2], size: 40)),
        ],
      ),
    );
  }
}

/// Placeholder Art Battle art: 3 cards + 2/1/3 podium.
class BattleArt extends StatelessWidget {
  const BattleArt();

  Widget _card(String e, double angle) => Transform.rotate(
        angle: angle,
        child: Container(
          width: 46,
          height: 58,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            boxShadow: const [
              BoxShadow(color: Color(0x22000000), blurRadius: 3)
            ],
          ),
          alignment: Alignment.center,
          child: Emoji(e, size: 28),
        ),
      );

  Widget _step(String n, double h, Color c) => Container(
        width: 42,
        height: h,
        color: c,
        alignment: Alignment.center,
        child: OutlinedText(n,
            size: 22, strokeWidth: 4, stroke: const Color(0xFF1D4FA6)),
      );

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 180,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _card('🥝', -0.15),
              const SizedBox(width: 2),
              _card('💧', 0),
              const SizedBox(width: 2),
              _card('🔥', 0.15),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _step('2', 34, const Color(0xFF4FC3F7)),
              _step('1', 46, const Color(0xFFFFD43B)),
              _step('3', 26, const Color(0xFFE8A15A)),
            ],
          ),
        ],
      ),
    );
  }
}
