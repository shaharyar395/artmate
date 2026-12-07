import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import 'battle_service.dart';

/// The room this phone is drawing in, kept on the device so a reconnect
/// can open the same match again.
class SavedRoom {
  const SavedRoom(this.roomId, this.mode, this.withFriend);
  final String roomId;

  /// `dt` or `battle`.
  final String mode;
  final bool withFriend;
}

class MatchLink {
  static const key = 'activeRoomId';

  /// True while a match route is on the navigator.
  static bool screenOpen = false;

  static Future<void> save(
    MatchInfo match, {
    required String mode,
    required bool withFriend,
  }) async {
    if (!match.online || match.roomId.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      key,
      jsonEncode({
        'roomId': match.roomId,
        'mode': mode,
        'withFriend': withFriend,
      }),
    );
  }

  static Future<SavedRoom?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final m = jsonDecode(raw);
      if (m is! Map) return null;
      final id = '${m['roomId'] ?? ''}';
      if (id.isEmpty) return null;
      return SavedRoom(id, '${m['mode'] ?? 'dt'}', m['withFriend'] == true);
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }
}

/// Full-screen freeze while this phone has no Firebase connection.
class ReconnectCover extends StatelessWidget {
  const ReconnectCover({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: AbsorbPointer(
        child: ColoredBox(
          color: const Color(0xCCFFFFFF),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Text(
                tr(context, 'reconnecting'),
                textAlign: TextAlign.center,
                style: nunito(20, weight: FontWeight.w800),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showOpponentLeftDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      content: Text(
        tr(ctx, 'opponentLeft'),
        textAlign: TextAlign.center,
        style: nunito(18, weight: FontWeight.w800),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(tr(ctx, 'home')),
        ),
      ],
    ),
  );
}
