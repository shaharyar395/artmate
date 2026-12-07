import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/dt_catalog.dart';
import '../../core/names.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import 'dt_game_screen.dart' show DtTemplatePicture;
import 'dt_start.dart' show dtTotalSteps;

/// Random Match: pick one of three pictures (or shuffle), then search for a
/// real buddy. Returns the picked picture.
class PickDrawingScreen extends StatefulWidget {
  const PickDrawingScreen({super.key});

  @override
  State<PickDrawingScreen> createState() => _PickDrawingScreenState();
}

class _PickDrawingScreenState extends State<PickDrawingScreen> {
  final math.Random _r = math.Random();
  late List<DtTemplate> _three = _deal();
  int _sel = 1;

  List<DtTemplate> _deal() {
    final app = AppScope.read(context);
    final all = [...kDtTemplates]..shuffle(_r);
    // "For you": a picture from one of your interests when we have one.
    final liked = all
        .where((t) => app.interests.any((i) => i.toLowerCase() == t.category))
        .toList();
    final forYou = liked.isNotEmpty ? liked.first : all.first;
    final rest = all.where((t) => t.id != forYou.id).take(2).toList();
    return [rest[0], forYou, rest[1]];
  }

  void _shuffle() {
    AppScope.read(context).tap();
    setState(() {
      _three = _deal();
      _sel = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    return Scaffold(
      backgroundColor: AppColors.pageBg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                children: [
                  const BackCircle(),
                  Expanded(
                    child: Center(
                      child: Text(tr(context, 'pickDrawing'),
                          style: nunito(21, weight: FontWeight.w900)),
                    ),
                  ),
                  const SizedBox(width: 38),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                itemCount: _three.length,
                separatorBuilder: (_, __) => const SizedBox(height: 14),
                itemBuilder: (_, i) {
                  final t = _three[i];
                  final sel = i == _sel;
                  return GestureDetector(
                    onTap: () {
                      AppScope.read(context).tap();
                      setState(() => _sel = i);
                    },
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: sel ? AppColors.chipBg : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: sel ? AppColors.blue : AppColors.border,
                                width: sel ? 2.5 : 1.2),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 92,
                                height: 80,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                padding: const EdgeInsets.all(6),
                                child: ArtSlot(
                                  asset: 'tpl_${t.id}.png',
                                  fallback: DtTemplatePicture(template: t),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(dtName(t),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: nunito(16.5,
                                            weight: FontWeight.w900)),
                                    const SizedBox(height: 2),
                                    Text(
                                        tr(context, 'nSteps',
                                            {'n': '${dtTotalSteps(t)}'}),
                                        style: nunito(13,
                                            weight: FontWeight.w600,
                                            color: AppColors.sub)),
                                  ],
                                ),
                              ),
                              if (sel)
                                const Icon(Icons.check_circle_rounded,
                                    color: AppColors.blue),
                            ],
                          ),
                        ),
                        if (i == 1)
                          Positioned(
                            right: 14,
                            top: -10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.coral,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text('★ ${tr(context, 'forYou')}',
                                  style: nunito(11.5,
                                      weight: FontWeight.w900,
                                      color: Colors.white)),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
              child: PrimaryButton(
                label: tr(context, 'letsDraw'),
                onPressed: () => Navigator.pop(context, _three[_sel]),
              ),
            ),
            TextButton.icon(
              onPressed: _shuffle,
              icon: const Icon(Icons.shuffle_rounded, color: AppColors.coral),
              label: Text(tr(context, 'shuffle'),
                  style: nunito(15,
                      weight: FontWeight.w800, color: AppColors.coral)),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}
