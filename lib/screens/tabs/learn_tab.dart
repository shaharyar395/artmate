import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/daily.dart';
import '../../core/learn_path.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../core/trace_art_model.dart';
import '../../core/trace_catalog.dart';
import '../../widgets/anim.dart';
import '../../widgets/common.dart';
import '../../widgets/trace_item_art.dart';
import '../battle/select_room_screen.dart';
import '../learn/my_progress_screen.dart';
import '../learn/topic_path_screen.dart';
import '../lobby_screen.dart';
import '../trace_art_screen.dart';
import '../trace_preview_screen.dart';

/// Learn tab: "Draw it step by step" demo, "Ready to draw?" with a few
/// pictures, and our Trace Art / Art Battle modes.
class LearnTab extends StatelessWidget {
  const LearnTab({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    if (s.learnIntroSeen) return const _Topics();
    final picks = kTraceItems.where((i) => !i.isNeon).toList();
    final start = DateTime.now().day % (picks.length - 6).clamp(1, 999);
    final six = picks.skip(start).take(6).toList();
    return Container(
      color: AppColors.pageBg,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              16, 12, 16, 24 + LobbyScreen.navSpace),
          children: [
            Center(
              child: OutlinedText(tr(context, 'stepByStep'),
                  size: 28,
                  fill: AppColors.coral,
                  stroke: Colors.white,
                  strokeWidth: 5),
            ),
            const SizedBox(height: 12),
            const _StepDemo(),
            const SizedBox(height: 22),
            // ------------------------------------------- ready to draw
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  SizedBox(
                    height: 168,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: six.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (_, i) => Pressable(
                        onTap: () => Navigator.of(context).push(
                            slideRoute(TracePreviewScreen(item: six[i]))),
                        child: Container(
                          width: 78,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          padding: const EdgeInsets.all(8),
                          child: TraceItemArt(item: six[i]),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(tr(context, 'readyToDraw'),
                      style: nunito(22, weight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  Text(tr(context, 'readyToDrawSub'),
                      textAlign: TextAlign.center,
                      style: nunito(14,
                          weight: FontWeight.w600, color: AppColors.sub)),
                  const SizedBox(height: 14),
                  PrimaryButton(
                    label: tr(context, 'letsStart'),
                    onPressed: s.setLearnIntroSeen,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text(tr(context, 'moreWays'),
                style: nunito(18, weight: FontWeight.w900)),
            const SizedBox(height: 12),
            ModeBanner(
              asset: 'banner_trace_art.png',
              title: 'TRACE\nART',
              colors: const [Color(0xFF63D3FF), Color(0xFFA6ECFF)],
              border: const Color(0xFF9FDFFF),
              art: const EmojiCluster(['🌿', '🐶', '✏️']),
              onTap: () => Navigator.of(context)
                  .push(slideRoute(const TraceArtScreen())),
            ),
            const SizedBox(height: 18),
            ModeBanner(
              asset: 'banner_art_battle.png',
              title: 'ART\nBATTLE',
              colors: const [Color(0xFFC6F78F), Color(0xFFA5EE68)],
              border: const Color(0xFF7FDD5E),
              art: const BattleArt(),
              onTap: () => Navigator.of(context)
                  .push(slideRoute(const SelectRoomScreen())),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Pick a topic to learn": topic cards → path of lessons, My progress,
/// and our Trace Art / Art Battle modes.
class _Topics extends StatelessWidget {
  const _Topics();

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    return Container(
      color: AppColors.pageBg,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              16, 12, 16, 24 + LobbyScreen.navSpace),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(tr(context, 'pickTopic'),
                      style: nunito(22, weight: FontWeight.w900)),
                ),
                Pressable(
                  onTap: () => Navigator.of(context)
                      .push(slideRoute(const MyProgressScreen())),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Emoji('🏆', size: 15),
                        const SizedBox(width: 4),
                        Text(tr(context, 'myProgress'),
                            style: nunito(13, weight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < kLearnTopics.length; i++) ...[
              StaggerIn(
                index: i,
                child: _TopicCard(topic: kLearnTopics[i]),
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 10),
            Text(tr(context, 'moreWays'),
                style: nunito(18, weight: FontWeight.w900)),
            const SizedBox(height: 12),
            ModeBanner(
              asset: 'banner_trace_art.png',
              title: 'TRACE\nART',
              colors: const [Color(0xFF63D3FF), Color(0xFFA6ECFF)],
              border: const Color(0xFF9FDFFF),
              art: const EmojiCluster(['🌿', '🐶', '✏️']),
              onTap: () => Navigator.of(context)
                  .push(slideRoute(const TraceArtScreen())),
            ),
            const SizedBox(height: 18),
            ModeBanner(
              asset: 'banner_art_battle.png',
              title: 'ART\nBATTLE',
              colors: const [Color(0xFFC6F78F), Color(0xFFA5EE68)],
              border: const Color(0xFF7FDD5E),
              art: const BattleArt(),
              onTap: () => Navigator.of(context)
                  .push(slideRoute(const SelectRoomScreen())),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({required this.topic});
  final LearnTopic topic;

  @override
  Widget build(BuildContext context) {
    final dark = topic.category == 'neon';
    return Pressable(
      onTap: () => Navigator.of(context)
          .push(slideRoute(TopicPathScreen(topic: topic))),
      child: Container(
        height: 118,
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [topic.a, topic.b]),
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
                color: Color(0x141B2B4B), blurRadius: 10, offset: Offset(0, 4)),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
        child: Row(
          children: [
            Expanded(
              child: Text(tr(context, topic.key),
                  style: nunito(22,
                      weight: FontWeight.w900,
                      color: dark ? Colors.white : AppColors.ink)),
            ),
            for (var i = 0; i < topic.emojis.length; i++)
              Bob(
                phase: i / 3,
                amplitude: 3,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Emoji(topic.emojis[i], size: i == 1 ? 42 : 32),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Today's lesson drawing itself one part at a time, on repeat.
class _StepDemo extends StatefulWidget {
  const _StepDemo();

  @override
  State<_StepDemo> createState() => _StepDemoState();
}

class _StepDemoState extends State<_StepDemo> {
  late final TraceItem _item = lessonOfTheDay();
  late final List<TracePart> _parts = _item.art.parts;
  int _shown = 1;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 700), (_) {
      if (!mounted) return;
      // Only animate while the Learn tab is the visible one.
      if (LobbyScreen.tab.value != 2) return;
      setState(() => _shown = _shown >= _parts.length + 2 ? 1 : _shown + 1);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = _parts.length;
    final shown = _shown.clamp(1, n);
    return Pressable(
      onTap: () => Navigator.of(context)
          .push(slideRoute(TracePreviewScreen(item: _item))),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFFFD9C7), width: 1.4),
          boxShadow: const [
            BoxShadow(
                color: Color(0x14FF7A59), blurRadius: 14, offset: Offset(0, 5)),
          ],
        ),
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 1.25,
              child: CustomPaint(
                painter: _PartialArtPainter(_parts, shown),
              ),
            ),
            const SizedBox(height: 10),
            Text(tr(context, 'stepOf', {'a': '$shown', 'b': '$n'}),
                style: nunito(13.5,
                    weight: FontWeight.w700, color: AppColors.sub)),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: shown / n),
                duration: const Duration(milliseconds: 400),
                builder: (_, v, __) => LinearProgressIndicator(
                  value: v,
                  minHeight: 8,
                  backgroundColor: AppColors.coralSoft,
                  valueColor:
                      const AlwaysStoppedAnimation(AppColors.coral),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PartialArtPainter extends CustomPainter {
  _PartialArtPainter(this.parts, this.shown);
  final List<TracePart> parts;
  final int shown;

  @override
  void paint(Canvas canvas, Size size) {
    // Faint guide of the whole picture, then the finished parts on top.
    canvas.saveLayer(Offset.zero & size,
        Paint()..color = const Color(0x22000000));
    paintTraceArt(canvas, size, TraceArt(parts: parts));
    canvas.restore();
    paintTraceArt(canvas, size, TraceArt(parts: parts.take(shown).toList()));
  }

  @override
  bool shouldRepaint(covariant _PartialArtPainter old) =>
      old.shown != shown || old.parts != parts;
}
