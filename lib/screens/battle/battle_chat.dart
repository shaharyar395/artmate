import 'package:flutter/material.dart';

import '../../battle/battle_data.dart' show BattlePlayer;
import '../../core/app_config.dart';
import '../../core/app_state.dart';
import '../../core/catalog.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../dt/dt_chat.dart';

/// Chat sheet for a live Art Battle (2 or 4 real players). Messages already
/// in [log] stay, and new ones appear while the sheet is open.
Future<void> showBattleChat({
  required BuildContext context,
  required int mySeat,
  required List<BattlePlayer> players,
  required ValueNotifier<List<(int, String)>> log,
  required ValueNotifier<int> othersStill,
  required void Function(String text) onSend,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    barrierColor: Colors.black.withOpacity(0.35),
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => _BattleChatSheet(
      mySeat: mySeat,
      players: players,
      log: log,
      othersStill: othersStill,
      onSend: onSend,
    ),
  );
}

class _BattleChatSheet extends StatefulWidget {
  const _BattleChatSheet({
    required this.mySeat,
    required this.players,
    required this.log,
    required this.othersStill,
    required this.onSend,
  });
  final int mySeat;
  final List<BattlePlayer> players;
  final ValueNotifier<List<(int, String)>> log;
  final ValueNotifier<int> othersStill;
  final void Function(String text) onSend;

  @override
  State<_BattleChatSheet> createState() => _BattleChatSheetState();
}

class _BattleChatSheetState extends State<_BattleChatSheet> {
  final TextEditingController _text = TextEditingController();
  final ScrollController _list = ScrollController();

  BattlePlayer? _player(int seat) {
    for (final p in widget.players) {
      if (p.seat == seat) return p;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    widget.log.addListener(_scrollDown);
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    widget.log.removeListener(_scrollDown);
    _text.dispose();
    _list.dispose();
    super.dispose();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_list.hasClients) {
        _list.animateTo(_list.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut);
      }
    });
  }

  void _send(String text) {
    if (text.trim().isEmpty) return;
    AppScope.read(context).tap();
    widget.onSend(text);
  }

  Future<void> _react() async {
    AppScope.read(context).tap();
    final pick = await showReactSheet(context);
    if (pick != null && mounted) _send(pick);
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewInsets.bottom;
    final me = AppScope.of(context);
    final canType = AppConfig.allowTextChatWithStrangers;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFDDDDDD),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            ValueListenableBuilder<int>(
              valueListenable: widget.othersStill,
              builder: (_, n, __) {
                final done = n == 0;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: done
                              ? const Color(0xFF3A8EF0)
                              : AppColors.switchGreen,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                          done
                              ? tr(context, 'friendDone')
                              : tr(context, 'friendStillDrawing',
                                  {'n': '$n'}),
                          style: nunito(13,
                              weight: FontWeight.w700,
                              color: done
                                  ? const Color(0xFF3A8EF0)
                                  : AppColors.switchGreen)),
                    ],
                  ),
                );
              },
            ),
            SizedBox(
              height: 230,
              child: ValueListenableBuilder<List<(int, String)>>(
                valueListenable: widget.log,
                builder: (_, log, __) {
                  if (log.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(tr(context, 'noMessages'),
                              style: nunito(16, weight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text(tr(context, 'sayHi'),
                              style: nunito(13,
                                  weight: FontWeight.w500,
                                  color: AppColors.sub)),
                        ],
                      ),
                    );
                  }
                  return ListView.builder(
                    controller: _list,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    itemCount: log.length,
                    itemBuilder: (_, i) {
                      final (seat, text) = log[i];
                      final mine = seat == widget.mySeat;
                      final p = _player(seat);
                      return _Line(
                        text: text,
                        mine: mine,
                        name: mine
                            ? tr(context, 'you')
                            : (p?.name ?? '${seat + 1}'),
                        avatar: mine ? me.avatarIndex : (p?.avatar ?? 0),
                      );
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  for (final e in const ['❤️', '😂', '👏', '🎨'])
                    GestureDetector(
                      onTap: () => _send(e),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        child: Emoji(e, size: 26),
                      ),
                    ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: _react,
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                          color: Color(0xFFEAF3FF), shape: BoxShape.circle),
                      child: const Icon(Icons.add_rounded,
                          color: Color(0xFF3A8EF0)),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F3F5),
                        borderRadius: BorderRadius.circular(23),
                      ),
                      child: canType
                          ? TextField(
                              controller: _text,
                              maxLength: 80,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (v) {
                                _send(v);
                                _text.clear();
                              },
                              style: nunito(15, weight: FontWeight.w600),
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                counterText: '',
                                isCollapsed: true,
                                hintText: tr(context, 'saySomething'),
                                hintStyle: nunito(15,
                                    weight: FontWeight.w500,
                                    color: const Color(0xFFA0A4AA)),
                              ),
                            )
                          : GestureDetector(
                              onTap: _react,
                              child: Text(tr(context, 'emojiOnly'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: nunito(13,
                                      weight: FontWeight.w600,
                                      color: const Color(0xFFA0A4AA))),
                            ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: () {
                      if (!canType) {
                        _react();
                        return;
                      }
                      _send(_text.text);
                      _text.clear();
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _text.text.trim().isNotEmpty
                            ? const Color(0xFF3A8EF0)
                            : const Color(0xFFEAF3FF),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.send_rounded,
                          size: 22,
                          color: _text.text.trim().isNotEmpty
                              ? Colors.white
                              : const Color(0xFF8DBBF5)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.text,
    required this.mine,
    required this.name,
    required this.avatar,
  });
  final String text;
  final bool mine;
  final String name;
  final int avatar;

  @override
  Widget build(BuildContext context) {
    final bubble = Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: mine ? const Color(0xFF3A8EF0) : const Color(0xFFF2F3F5),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 4),
            bottomRight: Radius.circular(mine ? 4 : 16),
          ),
        ),
        child: Text(text,
            style: nunito(15,
                weight: FontWeight.w600,
                color: mine ? Colors.white : const Color(0xFF2A2A2A))),
      ),
    );
    final face = Emoji(kAvatars[avatar % kAvatars.length], size: 24);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment:
            mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 34),
            child: Text(name,
                style: nunito(11,
                    weight: FontWeight.w700, color: AppColors.sub)),
          ),
          Row(
            mainAxisAlignment:
                mine ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: mine
                ? [bubble, const SizedBox(width: 6), face]
                : [face, const SizedBox(width: 6), bubble],
          ),
        ],
      ),
    );
  }
}
