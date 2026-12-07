import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/learn_path.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../core/trace_catalog.dart';
import '../../widgets/anim.dart';
import '../../widgets/common.dart';
import '../../widgets/trace_item_art.dart';
import '../lobby_screen.dart';

/// My progress: my drawings, colour wheel, map of topics and stickers.
class MyProgressScreen extends StatefulWidget {
  const MyProgressScreen({super.key});

  @override
  State<MyProgressScreen> createState() => _MyProgressScreenState();
}

/// Colour families of the wheel (translation keys) and their hue ranges.
const List<(String, Color)> _families = [
  ('colRed', Color(0xFFE53935)),
  ('colOrange', Color(0xFFFB8C00)),
  ('colYellow', Color(0xFFFDD835)),
  ('colGreen', Color(0xFF43A047)),
  ('colTeal', Color(0xFF14B8A6)),
  ('colBlue', Color(0xFF1E88E5)),
  ('colPurple', Color(0xFF8E24AA)),
  ('colPink', Color(0xFFEC407A)),
  ('colBrown', Color(0xFF8D6E63)),
  ('colGrey', Color(0xFF9E9E9E)),
  ('colBlack', Color(0xFF212121)),
  ('colWhite', Color(0xFFF5F5F5)),
];

int _familyOf(Color c) {
  final h = HSVColor.fromColor(c);
  if (h.value < 0.18) return 10;
  if (h.saturation < 0.12) return h.value > 0.9 ? 11 : 9;
  final hue = h.hue;
  if ((hue < 40) && h.value < 0.62) return 8; // brown
  if (hue < 15 || hue >= 345) return 0;
  if (hue < 40) return 1;
  if (hue < 70) return 2;
  if (hue < 160) return 3;
  if (hue < 190) return 4;
  if (hue < 250) return 5;
  if (hue < 300) return 6;
  return 7;
}

/// Stickers earned by finishing lessons: (emoji, name key, lessons needed).
const List<(String, String, int)> _stickers = [
  ('🦁', 'stBrave', 1),
  ('🌿', 'stNature', 2),
  ('🤗', 'stCaring', 3),
  ('📣', 'stCheer', 5),
  ('🔍', 'stCurious', 7),
  ('🏡', 'stFamily', 10),
  ('🤝', 'stFriends', 13),
  ('🌈', 'stHope', 16),
  ('😄', 'stJoy', 20),
  ('💝', 'stKind', 25),
  ('❤️', 'stLove', 30),
  ('🐢', 'stPatient', 40),
  ('🌙', 'stRest', 50),
  ('🎁', 'stSharing', 60),
  ('🧩', 'stTeam', 80),
  ('🙏', 'stThanks', 100),
];

class _MyProgressScreenState extends State<MyProgressScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final tabs = ['tabDrawings', 'tabColours', 'tabMap', 'tabStickers'];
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
                  const SizedBox(width: 10),
                  Text(tr(context, 'myProgress'),
                      style: nunito(21, weight: FontWeight.w900)),
                ],
              ),
            ),
            SizedBox(
              height: 46,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
                itemCount: tabs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () {
                    s.tap();
                    setState(() => _tab = i);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == _tab ? AppColors.blue : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                          color: i == _tab ? AppColors.blue : AppColors.border),
                    ),
                    child: Text(tr(context, tabs[i]),
                        style: nunito(14,
                            weight: FontWeight.w800,
                            color: i == _tab ? Colors.white : AppColors.ink)),
                  ),
                ),
              ),
            ),
            Expanded(
              child: switch (_tab) {
                0 => _drawings(s),
                1 => _colours(s),
                2 => _map(s),
                _ => _stickerGrid(s),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(String body) => Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Bob(child: Emoji('🌱', size: 80)),
              const SizedBox(height: 12),
              Text(body,
                  textAlign: TextAlign.center,
                  style: nunito(17, weight: FontWeight.w900)),
              const SizedBox(height: 16),
              SizedBox(
                width: 200,
                child: PrimaryButton(
                  label: tr(context, 'startDrawing'),
                  onPressed: () {
                    LobbyScreen.tab.value = 2;
                    Navigator.of(context).popUntil((r) => r.isFirst);
                  },
                ),
              ),
            ],
          ),
        ),
      );

  Widget _drawings(AppState s) {
    final list = s.album.reversed.toList();
    if (list.isEmpty) return _empty(tr(context, 'drawingsLiveHere'));
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3, mainAxisSpacing: 12, crossAxisSpacing: 12),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final e = list[i];
        final path = s.albumImagePath(e);
        final item = traceItemById(e.itemId);
        return Container(
          decoration: traceCardDecoration(item),
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.all(4),
          child: path != null && File(path).existsSync()
              ? Image.file(File(path), fit: BoxFit.cover)
              : TraceItemArt(item: item),
        );
      },
    );
  }

  Widget _colours(AppState s) {
    final found = <int>{};
    for (final id in s.traced) {
      for (final p in traceItemById(id).art.parts) {
        if (p.fill != null) found.add(_familyOf(Color(p.fill!)));
      }
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: CustomPaint(painter: _WheelPainter(found)),
        ),
        const SizedBox(height: 10),
        Center(
          child: Text('${found.length}/${_families.length}',
              style: nunito(20, weight: FontWeight.w900)),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            for (var i = 0; i < _families.length; i++)
              Opacity(
                opacity: found.contains(i) ? 1 : 0.35,
                child: Chip(
                  avatar: CircleAvatar(backgroundColor: _families[i].$2),
                  label: Text(tr(context, _families[i].$1),
                      style: nunito(12.5, weight: FontWeight.w700)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(tr(context, 'colourHint'),
            textAlign: TextAlign.center,
            style: nunito(13.5, weight: FontWeight.w600, color: AppColors.sub)),
      ],
    );
  }

  Widget _map(AppState s) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.25),
      itemCount: kLearnTopics.length + 1,
      itemBuilder: (_, i) {
        if (i == kLearnTopics.length) {
          return Center(
            child: Text(tr(context, 'mapHint'),
                textAlign: TextAlign.center,
                style: nunito(12.5,
                    weight: FontWeight.w600, color: AppColors.sub)),
          );
        }
        final t = kLearnTopics[i];
        final done = doneIn(t, s.traced);
        final open = done > 0;
        return Container(
          decoration: BoxDecoration(
            gradient: open
                ? LinearGradient(colors: [t.a, t.b])
                : null,
            color: open ? null : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          padding: const EdgeInsets.all(12),
          child: Opacity(
            opacity: open ? 1 : 0.45,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(open ? t.emojis.join(' ') : '🔒',
                    style: const TextStyle(fontSize: 22)),
                const Spacer(),
                Text(tr(context, t.key),
                    style: nunito(15,
                        weight: FontWeight.w900,
                        color: t.category == 'neon' && open
                            ? Colors.white
                            : AppColors.ink)),
                Text('$done/${t.items.length}',
                    style: nunito(12.5,
                        weight: FontWeight.w700,
                        color: t.category == 'neon' && open
                            ? Colors.white70
                            : AppColors.sub)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _stickerGrid(AppState s) {
    final n = s.traced.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.8,
          children: [
            for (final (e, key, need) in _stickers)
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                padding: const EdgeInsets.all(6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Opacity(
                      opacity: n >= need ? 1 : 0.18,
                      child: Text(e, style: const TextStyle(fontSize: 30)),
                    ),
                    const SizedBox(height: 4),
                    Text(tr(context, key),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: nunito(11.5,
                            weight: FontWeight.w800,
                            color: n >= need ? AppColors.ink : AppColors.navIdle)),
                    if (n < need)
                      Text('$n/$need',
                          style: nunito(10,
                              weight: FontWeight.w700,
                              color: AppColors.navIdle)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(tr(context, 'stickerHint'),
            textAlign: TextAlign.center,
            style: nunito(13.5, weight: FontWeight.w600, color: AppColors.sub)),
      ],
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.found);
  final Set<int> found;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 4;
    final n = _families.length;
    final sweep = math.pi * 2 / n;
    for (var i = 0; i < n; i++) {
      final rect = Rect.fromCircle(center: c, radius: r);
      canvas.drawArc(
          rect,
          -math.pi / 2 + i * sweep,
          sweep,
          true,
          Paint()
            ..color = found.contains(i)
                ? _families[i].$2
                : const Color(0xFFF1F3F6));
      canvas.drawArc(
          rect,
          -math.pi / 2 + i * sweep,
          sweep,
          true,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = Colors.white);
    }
    canvas.drawCircle(c, r * 0.35, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) =>
      old.found.length != found.length;
}
