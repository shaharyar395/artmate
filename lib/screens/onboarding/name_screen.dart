import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../widgets/anim.dart';
import '../../widgets/common.dart';
import 'avatar_screen.dart';

/// "What's your name?": text box (16 letters max) with a dice button that
/// makes up a cute name (Happy Otter, Cozy Owl…).
class NameScreen extends StatefulWidget {
  const NameScreen({super.key});

  @override
  State<NameScreen> createState() => _NameScreenState();
}

class _NameScreenState extends State<NameScreen>
    with SingleTickerProviderStateMixin {
  static const int maxLen = 16;
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();
  final math.Random _r = math.Random();
  late final AnimationController _dice = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 500));

  static const _adjectives = [
    'Happy', 'Cozy', 'Kind', 'Lucky', 'Sunny', 'Brave', 'Jolly', 'Sleepy',
    'Fluffy', 'Bouncy', 'Gentle', 'Sparkly', 'Silly', 'Clever', 'Merry',
  ];
  static const _animals = [
    'Otter', 'Owl', 'Panda', 'Puppy', 'Kitten', 'Bunny', 'Fox', 'Koala',
    'Penguin', 'Duckling', 'Hamster', 'Lamb', 'Seal', 'Bear', 'Chick',
  ];

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _dice.dispose();
    super.dispose();
  }

  void _random() {
    AppScope.read(context).tap();
    _dice.forward(from: 0);
    String name;
    do {
      name =
          '${_adjectives[_r.nextInt(_adjectives.length)]} ${_animals[_r.nextInt(_animals.length)]}';
    } while (name.length > maxLen);
    _text.value = TextEditingValue(
        text: name, selection: TextSelection.collapsed(offset: name.length));
  }

  void _continue() {
    final name = _text.text.trim();
    if (name.isEmpty) return;
    AppScope.read(context).setUsername(name);
    _focus.unfocus();
    Navigator.of(context).push(fadeRoute(const AvatarScreen()));
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    final len = _text.text.characters.length;
    final ok = _text.text.trim().isNotEmpty;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: BrushBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            child: Column(
              children: [
                // Mascot
                StaggerIn(
                  fromScale: 0.4,
                  offset: const Offset(0, -0.3),
                  child: Bob(
                    amplitude: 7,
                    child: SizedBox(
                      height: 130,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Emoji('🦇', size: 28),
                          const SizedBox(width: 18),
                          Transform.rotate(
                              angle: -0.15,
                              child: const Emoji('🐧', size: 78)),
                          Transform.rotate(
                              angle: 0.15,
                              child: const Emoji('🐧', size: 78)),
                          const SizedBox(width: 18),
                          const Emoji('👻', size: 28),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                StaggerIn(
                  index: 2,
                  child: Text(tr(context, 'nameTitle'),
                      style: nunito(26, weight: FontWeight.w900)),
                ),
                const SizedBox(height: 18),
                StaggerIn(
                  index: 4,
                  child: Container(
                    height: 58,
                    padding: const EdgeInsets.only(left: 16, right: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: _focus.hasFocus
                              ? AppColors.selectBlue
                              : AppColors.border,
                          width: 2),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _text,
                            focusNode: _focus,
                            maxLength: maxLen,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _continue(),
                            onTap: () => setState(() {}),
                            style: nunito(18, weight: FontWeight.w700),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              counterText: '',
                              hintText: tr(context, 'nameHint'),
                              hintStyle: nunito(17,
                                  weight: FontWeight.w500,
                                  color: const Color(0xFFA6ABB2)),
                            ),
                          ),
                        ),
                        // Dice: random name
                        GestureDetector(
                          onTap: _random,
                          child: RotationTransition(
                            turns: CurvedAnimation(
                                parent: _dice, curve: Curves.easeOutBack),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFE8EE),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              alignment: Alignment.center,
                              child: const Emoji('🎲', size: 26),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6, right: 4),
                    child: Text('$len/$maxLen',
                        style: nunito(13,
                            weight: FontWeight.w600, color: AppColors.sub)),
                  ),
                ),
                const SizedBox(height: 22),
                StaggerIn(
                  index: 6,
                  child: PrimaryButton(
                    label: tr(context, 'continue'),
                    enabled: ok,
                    onPressed: _continue,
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
