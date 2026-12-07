import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/learn_path.dart';
import '../../core/names.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../core/trace_catalog.dart';
import '../../widgets/common.dart';
import '../../widgets/trace_item_art.dart';
import '../trace_preview_screen.dart';
import 'my_progress_screen.dart';

/// One Learn topic: today's lesson card and "My drawing path" with levels.
/// Lessons open one after another as you finish them.
class TopicPathScreen extends StatefulWidget {
  const TopicPathScreen({super.key, required this.topic});
  final LearnTopic topic;

  @override
  State<TopicPathScreen> createState() => _TopicPathScreenState();
}

int _steps(TraceItem i) => i.art.guideParts.length;

class _TopicPathScreenState extends State<TopicPathScreen> {
  late LearnTopic _topic = widget.topic;

  void _open(TraceItem item) {
    Navigator.of(context).push(slideRoute(TracePreviewScreen(item: item)));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final items = _topic.items;
    final cur = currentLesson(_topic, s.traced);
    final curItem = items[cur];
    final levels = (items.length / kLessonsPerLevel).ceil();
    return Scaffold(
      backgroundColor: AppColors.pageBg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Row(
                children: [
                  const BackCircle(),
                  const SizedBox(width: 6),
                  PopupMenuButton<LearnTopic>(
                    onSelected: (t) => setState(() => _topic = t),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    itemBuilder: (ctx) => [
                      for (final t in kLearnTopics)
                        PopupMenuItem(
                          value: t,
                          child: Text('${t.emojis.first}  ${tr(ctx, t.key)}',
                              style: nunito(15, weight: FontWeight.w700)),
                        ),
                    ],
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(tr(context, _topic.key),
                            style: nunito(21, weight: FontWeight.w900)),
                        const Icon(Icons.expand_more_rounded),
                      ],
                    ),
                  ),
                  const Spacer(),
                  _ProgressButton(
                    onTap: () => Navigator.of(context)
                        .push(slideRoute(const MyProgressScreen())),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  // ----------------------------------------- lesson card
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x141B2B4B),
                            blurRadius: 12,
                            offset: Offset(0, 4)),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                                width: 84,
                                height: 84,
                                padding: const EdgeInsets.all(6),
                                decoration: traceCardDecoration(curItem),
                                child: TraceItemArt(item: curItem)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.switchGreen,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                        tr(context, 'lessonN',
                                            {'n': '${cur + 1}'}),
                                        style: nunito(11,
                                            weight: FontWeight.w900,
                                            color: Colors.white)),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(traceName(curItem),
                                      style: nunito(18,
                                          weight: FontWeight.w900)),
                                  Text(
                                      tr(context, 'nSteps',
                                          {'n': '${_steps(curItem)}'}),
                                      style: nunito(13,
                                          weight: FontWeight.w600,
                                          color: AppColors.sub)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        PrimaryButton(
                          label: tr(context, 'startBtn'),
                          onPressed: () => _open(curItem),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(tr(context, 'myDrawingPath'),
                      style: nunito(17, weight: FontWeight.w900)),
                  const SizedBox(height: 10),
                  for (var l = 0; l < levels; l++) ...[
                    _LevelHeader(
                      level: l,
                      open: lessonOpen(_topic, l * kLessonsPerLevel, s.traced),
                    ),
                    const SizedBox(height: 8),
                    for (var i = l * kLessonsPerLevel;
                        i < items.length && i < (l + 1) * kLessonsPerLevel;
                        i++) ...[
                      _LessonRow(
                        item: items[i],
                        done: s.traced.contains(items[i].id),
                        now: i == cur && !s.traced.contains(items[i].id),
                        open: lessonOpen(_topic, i, s.traced),
                        onTap: () => _open(items[i]),
                      ),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 6),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressButton extends StatelessWidget {
  const _ProgressButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
    );
  }
}

class _LevelHeader extends StatelessWidget {
  const _LevelHeader({required this.level, required this.open});
  final int level;
  final bool open;

  @override
  Widget build(BuildContext context) {
    const tints = [
      Color(0xFFDFF7E6),
      Color(0xFFE3EEFF),
      Color(0xFFEDE4FF),
      Color(0xFFFFEBD6),
      Color(0xFFFFF4C7),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: tints[level % tints.length],
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Emoji(open ? '🏅' : '🔒', size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(context, 'levelN', {'n': '${level + 1}'}),
                    style: nunito(15, weight: FontWeight.w900)),
                Text(tr(context, kLevelKeys[level % kLevelKeys.length]),
                    style: nunito(12,
                        weight: FontWeight.w600, color: AppColors.sub)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LessonRow extends StatelessWidget {
  const _LessonRow({
    required this.item,
    required this.done,
    required this.now,
    required this.open,
    required this.onTap,
  });
  final TraceItem item;
  final bool done;
  final bool now;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget trailing;
    if (done) {
      trailing = const Icon(Icons.check_circle_rounded,
          color: AppColors.switchGreen);
    } else if (now) {
      trailing = Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.switchGreen,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(tr(context, 'nowBadge'),
            style: nunito(11, weight: FontWeight.w900, color: Colors.white)),
      );
    } else if (!open) {
      trailing = const Icon(Icons.lock_rounded, color: Color(0xFFFFB400));
    } else {
      trailing = const Icon(Icons.chevron_right_rounded, color: AppColors.sub);
    }
    return Opacity(
      opacity: open ? 1 : 0.55,
      child: Pressable(
        onTap: open
            ? onTap
            : () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                duration: const Duration(milliseconds: 1400),
                content: Text(tr(context, 'finishPrevious')))),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: now ? AppColors.switchGreen : AppColors.border,
                width: now ? 2 : 1),
          ),
          child: Row(
            children: [
              Container(
                  width: 44,
                  height: 44,
                  padding: const EdgeInsets.all(3),
                  decoration: traceCardDecoration(item),
                  child: TraceItemArt(item: item)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(traceName(item),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: nunito(15, weight: FontWeight.w800)),
                    Text(tr(context, 'nSteps', {'n': '${item.art.guideParts.length}'}),
                        style: nunito(12,
                            weight: FontWeight.w600, color: AppColors.sub)),
                  ],
                ),
              ),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}
