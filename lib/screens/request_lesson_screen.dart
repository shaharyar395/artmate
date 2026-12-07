import 'package:flutter/material.dart';

import '../battle/battle_service.dart';
import '../core/app_state.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../widgets/anim.dart';
import '../widgets/common.dart';

/// "Request content": pick the art style you'd like more pictures in.
class RequestLessonScreen extends StatefulWidget {
  const RequestLessonScreen({super.key});

  @override
  State<RequestLessonScreen> createState() => _RequestLessonScreenState();
}

class _Style {
  const _Style(this.id, this.key, this.emoji, this.a, this.b);
  final String id;
  final String key;
  final String emoji;
  final Color a;
  final Color b;
}

const _styles = [
  _Style('pop', 'stylePop', '💥', Color(0xFFFF7A59), Color(0xFFFFC93C)),
  _Style('watercolor', 'styleWater', '🎨', Color(0xFF7CC6FF), Color(0xFFB8F2E6)),
  _Style('pencil', 'stylePencil', '✏️', Color(0xFFCBD5E1), Color(0xFFF1F5F9)),
  _Style('minimal', 'styleMinimal', '⚪', Color(0xFFE2E8F0), Color(0xFFFFFFFF)),
  _Style('cartoon', 'styleCartoon', '🐱', Color(0xFFFFB4C6), Color(0xFFFFE3EC)),
  _Style('pixel', 'stylePixel', '👾', Color(0xFF8B5CF6), Color(0xFFC4B5FD)),
  _Style('kawaii', 'styleKawaii', '🍡', Color(0xFFFDA4AF), Color(0xFFFDE68A)),
  _Style('neon', 'styleNeon', '✨', Color(0xFF0F172A), Color(0xFF14B8A6)),
];

class _RequestLessonScreenState extends State<RequestLessonScreen> {
  String? _pick;
  final TextEditingController _other = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _other.dispose();
    super.dispose();
  }

  bool get _ready => _pick != null || _other.text.trim().isNotEmpty;

  Future<void> _send() async {
    if (!_ready || _sending) return;
    setState(() => _sending = true);
    await ensureBattleOnline();
    await BattleService.instance
        .sendContentRequest(_pick ?? 'other', _other.text.trim());
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Column(children: [
          const Emoji('💌', size: 48),
          const SizedBox(height: 8),
          Text(tr(ctx, 'requestThanks'),
              textAlign: TextAlign.center,
              style: nunito(19, weight: FontWeight.w900)),
        ]),
        content: Text(tr(ctx, 'requestThanksBody'),
            textAlign: TextAlign.center,
            style: nunito(14, weight: FontWeight.w600, color: AppColors.sub)),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr(ctx, 'ok'))),
        ],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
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
                      child: Text(tr(context, 'requestLesson'),
                          style: nunito(21, weight: FontWeight.w900)),
                    ),
                  ),
                  const SizedBox(width: 38),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
                children: [
                  Text(tr(context, 'pickStyle'),
                      style: nunito(18, weight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  Text(tr(context, 'pickStyleSub'),
                      style: nunito(13.5,
                          weight: FontWeight.w600, color: AppColors.sub)),
                  const SizedBox(height: 14),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _styles.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: 0.95,
                    ),
                    itemBuilder: (_, i) {
                      final st = _styles[i];
                      final sel = _pick == st.id;
                      return StaggerIn(
                        index: i,
                        step: const Duration(milliseconds: 40),
                        child: GestureDetector(
                          onTap: () {
                            s.tap();
                            setState(() => _pick = sel ? null : st.id);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color:
                                      sel ? AppColors.teal : AppColors.border,
                                  width: sel ? 3 : 1.2),
                            ),
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              children: [
                                Expanded(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [st.a, st.b],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    alignment: Alignment.center,
                                    child: Emoji(st.emoji, size: 48),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(tr(context, st.key),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: nunito(15,
                                              weight: FontWeight.w800)),
                                    ),
                                    SelectMark(selected: sel, size: 22),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  Text(tr(context, 'otherStyle'),
                      style: nunito(16, weight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _other,
                    maxLength: 60,
                    onChanged: (_) => setState(() {}),
                    style: nunito(15, weight: FontWeight.w600),
                    decoration: InputDecoration(
                      hintText: tr(context, 'otherStyleHint'),
                      counterText: '',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: _sending
                  ? const SizedBox(
                      height: 52,
                      child: Center(child: CircularProgressIndicator()))
                  : PrimaryButton(
                      label: tr(context, 'continue'),
                      enabled: _ready,
                      onPressed: _send,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
