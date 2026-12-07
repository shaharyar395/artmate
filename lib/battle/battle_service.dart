import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../core/app_config.dart';
import '../core/country_detect.dart';
import '../core/strings.dart';
import 'battle_data.dart';
import 'bot_player.dart';

/// Snackbar / error line when a real match could not be opened.
String matchFailText(BuildContext context, String fallbackKey) {
  final e = BattleService.lastError;
  if (e == null || e.isEmpty) return tr(context, fallbackKey);
  final detail = e.length > 180 ? '${e.substring(0, 180)}…' : e;
  return '${tr(context, 'matchConnectFail')}\n$detail';
}

/// Result of matchmaking: who is in the room and when the round starts.
class MatchInfo {
  MatchInfo({
    required this.roomId,
    required this.templateId,
    required this.size,
    required this.mySeat,
    required this.players,
    required this.startAt,
    required this.online,
  });

  final String roomId;
  final String templateId;
  final int size;
  final int mySeat;
  final List<BattlePlayer> players; // index = seat
  final int startAt; // server-time ms
  final bool online;
}

/// What an active room looks like when this phone checks it again.
class RoomSnap {
  const RoomSnap({required this.fate, this.match});

  /// `active`, `opponent_left`, `closed`, or `unknown` (read failed).
  final String fate;
  final MatchInfo? match;
}

/// Somebody with the app open, shown in the Global Lobby.
class OnlineUser {
  const OnlineUser({
    required this.uid,
    required this.name,
    required this.avatar,
    required this.status,
    this.country = '',
    this.countryName = '',
    this.x,
    this.y,
  });
  final String uid;
  final String name;
  final int avatar;
  final String status; // idle, searching, busy, away
  final String country;
  final String countryName;
  /// Where they stand in the Global Lobby, 0..1. Null until they move.
  final double? x;
  final double? y;
}

/// A message in the Global Lobby chat.
class LobbyMessage {
  const LobbyMessage({
    required this.uid,
    required this.name,
    required this.avatar,
    required this.text,
    required this.ts,
    this.country = '',
  });
  final String uid;
  final String name;
  final int avatar;
  final String text;
  final int ts;
  final String country;
}

/// Matchmaking + live sync. [BattleService.instance] is set in main():
/// the Firebase version when Firebase is configured, otherwise offline bots.
abstract class BattleService {
  static BattleService instance = OfflineBattleService();

  /// Last reason a real match could not be opened. Shown on the search screen.
  static String? lastError;

  bool get isOnline;

  /// Current time on the shared clock (server time when online).
  int now();

  Future<MatchInfo?> findMatch({
    required int size,
    required String templateId,
    required String name,
    required int avatar,
    String? queue,
    bool joinOnly = false,
    int? waitMs,
    bool fillBots = false,
  });

  /// How long a private (room code) room stays open for a friend to join.
  static const int privateRoomMs = 120000;

  /// Public 2- and 4-player search. If nobody joins, the search ends.
  static const int publicSearchMs = 60000;

  Future<void> cancelSearch();

  /// Live strokes/progress of the human players in the room, keyed by seat.
  Stream<Map<int, SeatState>> watchRoom(String roomId);

  Future<void> sendStroke(String roomId, int seat, BStroke stroke);
  Future<void> removeLastStroke(String roomId, int seat);
  Future<void> setStrokes(String roomId, int seat, List<BStroke> strokes);
  Future<void> sendState(String roomId, int seat, SeatState state);
  Future<void> leave(String roomId, int seat);

  /// Marks this player connected in an active room and queues
  /// `connected: false` for when the socket drops.
  Future<void> markPlayerConnected(String roomId) async {}

  /// Intentional exit from an active room.
  Future<void> markOpponentLeft(String roomId) async {}

  /// Firebase `.info/connected`. Empty offline.
  Stream<bool> watchConnected() => const Stream.empty();

  /// One read of `.info/connected`.
  Future<bool> linkUp() async => false;

  /// `active`, `opponent_left`, or `closed` for [roomId].
  Stream<String> watchRoomEnd(String roomId) => const Stream.empty();

  /// Reads room status without changing it. `unknown` if the read fails.
  Future<RoomSnap> readRoom(String roomId) async =>
      const RoomSnap(fate: 'unknown');

  /// Quick chat messages in a room: (seat, text).
  Future<void> sendChat(String roomId, int seat, String text) async {}
  Stream<(int, String)> watchChat(String roomId) => const Stream.empty();

  /// Marks this phone as online so a search on another phone can find it,
  /// even when this phone is not on the search page. [status] is idle,
  /// searching, busy, or away.
  Future<void> pulseOnline({
    required String name,
    required int avatar,
    required bool foreground,
  }) async {}

  /// This phone is in a search or a match, so another search must not grab it.
  Future<void> holdOnline(String status) async {}

  /// Free again: another player's search may connect to this phone.
  Future<void> releaseOnline() async {}

  /// A search on another phone asked this phone to join. Null when none.
  Stream<Map<String, dynamic>?> watchInvite() => const Stream.empty();

  Future<void> clearInvite() async {}

  /// This phone's anonymous id (null offline).
  String? get myUid => null;

  /// Show or hide this phone in the Global Lobby.
  Future<void> setLobbyVisible(bool visible) async {}

  /// Walk to a spot in the Global Lobby. [x] and [y] are 0..1.
  Future<void> moveInLobby(double x, double y) async {}

  /// People with the app open right now (not hidden), newest first.
  Stream<List<OnlineUser>> watchOnline() => Stream.value(const []);

  /// Global Lobby chat (last 40 messages, live).
  Future<void> sendGlobalChat(String name, int avatar, String text) async {}
  Stream<List<LobbyMessage>> watchGlobalChat() => Stream.value(const []);

  /// Friend codes: 6 letters that point to this phone's id.
  Future<void> registerFriendCode(String code, String name, int avatar) async {}

  /// Looks up a friend code: (uid, name, avatar) or null.
  Future<(String, String, int)?> lookupFriendCode(String code) async => null;

  /// Asks one person to draw together in private room [code].
  Future<bool> sendFriendInvite(String toUid,
          {required String code,
          required String templateId,
          required String name,
          required int avatar}) async =>
      false;

  /// A request for new pictures from the Request Lesson page.
  Future<void> sendContentRequest(String style, String note) async {}

  /// One-off events inside a room (gifts, friend requests), live for both
  /// players. Each event is a small map with at least 'type' and 'seat'.
  Future<void> sendRoomEvent(String roomId, Map<String, dynamic> event) async {}
  Stream<Map<String, dynamic>> watchRoomEvents(String roomId) =>
      const Stream.empty();

  /// Room with only bots (used offline, or if online matching fails).
  static MatchInfo botMatch({
    required int size,
    required String templateId,
    required String name,
    required int avatar,
    required int startAt,
  }) {
    final roomId = 'local-$startAt';
    final rnd = math.Random(startAt);
    return MatchInfo(
      roomId: roomId,
      templateId: templateId,
      size: size,
      mySeat: 0,
      online: false,
      startAt: startAt + 1200,
      players: [
        BattlePlayer(
            id: 'me', seat: 0, name: name, avatar: avatar, bot: false),
        for (var s = 1; s < size; s++)
          BattlePlayer(
              id: 'bot$s',
              seat: s,
              name: botName(rnd.nextInt(100000)),
              avatar: rnd.nextInt(12),
              bot: true),
      ],
    );
  }
}

/// Connects matchmaking to Firebase when the app started offline.
Future<void> ensureBattleOnline() async {
  if (BattleService.instance.isOnline) return;
  for (var attempt = 0; attempt < 3; attempt++) {
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      if (Firebase.apps.isEmpty) return;
      BattleService.instance = await FirebaseBattleService.create()
          .timeout(const Duration(seconds: 10));
      if (BattleService.instance.isOnline) {
        debugPrint('Firebase match connected');
        return;
      }
    } catch (e) {
      BattleService.lastError = '$e';
      debugPrint('Firebase match connect failed: $e');
      await Future.delayed(const Duration(seconds: 1));
    }
  }
}

// =====================================================================
// Offline
// =====================================================================
class OfflineBattleService extends BattleService {
  Completer<MatchInfo?>? _pending;

  @override
  bool get isOnline => false;

  @override
  int now() => DateTime.now().millisecondsSinceEpoch;

  @override
  Future<MatchInfo?> findMatch({
    required int size,
    required String templateId,
    required String name,
    required int avatar,
    String? queue,
    bool joinOnly = false,
    int? waitMs,
    bool fillBots = false,
  }) {
    final c = Completer<MatchInfo?>();
    _pending = c;
    // Offline there are no other phones: private rooms can't be joined or
    // hosted (the caller falls back to a computer buddy / "not found").
    if (joinOnly || !fillBots) {
      BattleService.lastError ??= 'not signed in to matches';
      Future.delayed(const Duration(milliseconds: 1200), () {
        if (!c.isCompleted) c.complete(null);
      });
      return c.future;
    }
    final wait = 2200 + math.Random().nextInt(2500);
    Future.delayed(Duration(milliseconds: wait), () {
      if (!c.isCompleted) {
        c.complete(BattleService.botMatch(
            size: size,
            templateId: templateId,
            name: name,
            avatar: avatar,
            startAt: now()));
      }
    });
    return c.future;
  }

  @override
  Future<void> cancelSearch() async {
    final c = _pending;
    if (c != null && !c.isCompleted) c.complete(null);
  }

  @override
  Stream<Map<int, SeatState>> watchRoom(String roomId) => const Stream.empty();
  @override
  Future<void> sendStroke(String roomId, int seat, BStroke stroke) async {}
  @override
  Future<void> removeLastStroke(String roomId, int seat) async {}
  @override
  Future<void> setStrokes(
      String roomId, int seat, List<BStroke> strokes) async {}
  @override
  Future<void> sendState(String roomId, int seat, SeatState state) async {}
  @override
  Future<void> leave(String roomId, int seat) async {}
}

// =====================================================================
// Firebase Realtime Database
// =====================================================================
//
// matchmaking/p2, p4, dt_public = { roomId, count, ts }   one open public room
// matchmaking/online/<uid> = { name, avatar, status, ts, invite? }
//   status idle = anywhere in the app, a search may connect to this phone
// rooms/<id>/players/<uid> = {id, seat, name, avatar}
// rooms/<id>/meta = {status:'started', tpl, size, startAt, players:{s0:{..}}}
// rooms/<id>/live/s<seat>/strokes/<pushId> = "encoded stroke"
// rooms/<id>/live/s<seat>/state = {step, fin, acc, finAt, left}
//
class FirebaseBattleService extends BattleService {
  FirebaseBattleService(this._db) {
    _loadCountry();
  }

  final FirebaseDatabase _db;
  int _offset = 0;

  /// How long the host waits for humans before filling seats with bots.
  /// Public 2- and 4-player games do not use this: they wait until every
  /// seat is a real player.
  static const int hostWaitMs = 15000;
  /// A room stays joinable for this long after its timestamp is refreshed.
  static const int openWindowMs = 20000;

  Completer<MatchInfo?>? _pending;
  final List<StreamSubscription> _subs = [];
  Timer? _timer;
  String? _roomId;
  String? _uid;
  String? _queue;
  bool _isHost = false;
  bool _held = false;
  String _status = 'idle';
  double? _lx;
  double? _ly;
  String _country = '';
  String _countryName = '';
  Future<void>? _countryOnce;
  String _presenceName = '';
  int _presenceAvatar = 0;
  bool _disconnectArmed = false;
  bool _hidden = false;
  Timer? _inviteTimer;

  /// Prints the exact Firebase error (permission, auth, network) for a
  /// Realtime Database read or write. Shows in the Xcode and Android Studio
  /// consoles as `[Firebase]`.
  void _logDb(String op, String path, Object error, [StackTrace? stack]) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? _uid;
    debugPrint(
      '[Firebase] $op failed\n'
      '  path: $path\n'
      '  uid: ${uid ?? '(not signed in)'}\n'
      '  error: $error',
    );
    if (stack != null) debugPrint('$stack');
  }

  Future<T> _logged<T>(String op, String path, Future<T> future) async {
    try {
      return await future;
    } catch (e, st) {
      _logDb(op, path, e, st);
      rethrow;
    }
  }

  Stream<T> _observe<T>(String path, Stream<T> stream) {
    return stream.handleError((Object e, StackTrace st) {
      _logDb('observe', path, e, st);
    });
  }

  static Future<FirebaseBattleService> create() async {
    final auth = FirebaseAuth.instance;
    if (auth.currentUser == null) await auth.signInAnonymously();
    // google-services.json has no database URL until Realtime Database is
    // created, so the URL is given explicitly (AppConfig.firebaseDatabaseUrl).
    final db = AppConfig.firebaseDatabaseUrl.isEmpty
        ? FirebaseDatabase.instance
        : FirebaseDatabase.instanceFor(
            app: Firebase.app(), databaseURL: AppConfig.firebaseDatabaseUrl);
    final s = FirebaseBattleService(db);
    s._uid = auth.currentUser?.uid;
    try {
      final ev = await s
          ._logged(
            'observe',
            '.info/serverTimeOffset',
            s._db.ref('.info/serverTimeOffset').onValue.first,
          )
          .timeout(const Duration(seconds: 4));
      s._offset = (ev.snapshot.value as num?)?.toInt() ?? 0;
    } catch (e, st) {
      s._logDb('observe', '.info/serverTimeOffset', e, st);
    }
    return s;
  }

  @override
  bool get isOnline => true;

  @override
  int now() => DateTime.now().millisecondsSinceEpoch + _offset;

  void _clearSubs() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _timer?.cancel();
    _timer = null;
    _inviteTimer?.cancel();
    _inviteTimer = null;
  }

  void _finish(MatchInfo? result) {
    _clearSubs();
    final c = _pending;
    if (c != null && !c.isCompleted) c.complete(result);
    final private = _queue != null && _queue!.startsWith('dt_code_');
    if (result != null || private) {
      holdOnline('busy');
    } else {
      releaseOnline();
    }
  }

  @override
  Future<MatchInfo?> findMatch({
    required int size,
    required String templateId,
    required String name,
    required int avatar,
    String? queue,
    bool joinOnly = false,
    int? waitMs,
    bool fillBots = false,
  }) async {
    _clearSubs();
    BattleService.lastError = null;
    final window = waitMs ?? openWindowMs;
    final c = Completer<MatchInfo?>();
    _pending = c;
    _roomId = null;
    _isHost = false;
    const writeTimeout = Duration(seconds: 15);
    var logPath = 'matchmaking';
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid ??
          (await FirebaseAuth.instance.signInAnonymously()).user!.uid;
      _uid = uid;
      if (c.isCompleted) return c.future;
      final qName = queue ?? 'p$size';
      final mm = _db.ref('matchmaking/$qName');
      logPath = 'matchmaking/$qName';
      _queue = qName;
      _queueTemplate = templateId;
      if (!joinOnly) {
        await holdOnline(qName.startsWith('dt_code_') ? 'busy' : 'searching');
      }
      final newRoomId = _db.ref('rooms').push().key!;

      var joined = false;
      final res = await _logged('runTransaction', logPath, mm.runTransaction((cur) {
        joined = false;
        final t = now();
        if (cur is Map) {
          final count = (cur['count'] as num?)?.toInt() ?? 0;
          final ts = (cur['ts'] as num?)?.toInt() ?? 0;
          if (count > 0 && count < size && t - ts < window) {
            joined = true;
            return Transaction.success(
                {'roomId': cur['roomId'], 'count': count + 1, 'ts': ts});
          }
        }
        // A code join must never write the slot. success(null) deletes it.
        if (joinOnly) return Transaction.abort();
        return Transaction.success({'roomId': newRoomId, 'count': 1, 'ts': t});
      })).timeout(writeTimeout);

      String? roomId;
      int? seat;
      if (res.committed && !(joinOnly && !joined)) {
        final v = res.snapshot.value;
        if (v is Map && v['roomId'] != null) {
          roomId = '${v['roomId']}';
          seat = ((v['count'] as num?)?.toInt() ?? 1) - 1;
        }
      }
      // The transaction often sees an empty cache and does not commit. Read
      // the server once, then join that room or write a new one with set().
      if (roomId == null) {
        final snap =
            await _logged('get', logPath, mm.get()).timeout(writeTimeout);
        final cur = snap.value;
        final t = now();
        var open = false;
        var count = 0;
        if (cur is Map) {
          count = (cur['count'] as num?)?.toInt() ?? 0;
          final ts = (cur['ts'] as num?)?.toInt() ?? 0;
          open = count > 0 && count < size && t - ts < window;
        }
        if (open) {
          roomId = '${(cur as Map)['roomId']}';
          seat = count;
          await _logged(
                  'update', logPath, mm.update({'count': count + 1, 'ts': (cur)['ts']}))
              .timeout(writeTimeout);
        } else if (!joinOnly) {
          roomId = newRoomId;
          seat = 0;
          logPath = 'rooms/$newRoomId';
          await _logged(
            'set',
            logPath,
            _db.ref('rooms/$newRoomId').set({
              'meta': {'status': 'open', 'tpl': templateId, 'size': size},
            }),
          ).timeout(writeTimeout);
          logPath = 'matchmaking/$qName';
          await _logged(
            'set',
            logPath,
            mm.set({'roomId': newRoomId, 'count': 1, 'ts': t}),
          ).timeout(writeTimeout);
        }
      }
      if (roomId == null || seat == null || seat < 0) {
        BattleService.lastError ??=
            joinOnly ? 'room not open' : 'match slot was not saved';
        if (!c.isCompleted) c.complete(null);
        return c.future;
      }
      final room = _db.ref('rooms/$roomId');
      final meRef = room.child('players/$uid');

      // Cancelled while we were joining: undo and stop.
      Future<MatchInfo?> bail() async {
        try {
          await _logged('remove', 'rooms/$roomId/players/$uid', meRef.remove())
              .timeout(writeTimeout);
          if (seat == 0) await _closeOpenRoom(mm, roomId!);
        } catch (_) {}
        return c.future;
      }

      if (c.isCompleted) return bail();
      _roomId = roomId;
      _isHost = seat == 0;

      logPath = 'rooms/$roomId/players/$uid';
      await _logged(
        'set',
        logPath,
        meRef.set({
          'id': uid,
          'seat': seat,
          'name': name,
          'avatar': avatar,
          'tpl': templateId,
        }),
      ).timeout(writeTimeout);
      await _logged('onDisconnect', logPath, meRef.onDisconnect().remove())
          .timeout(writeTimeout);
      if (c.isCompleted) return bail();

      if (_isHost) {
        _hostWait(c, room, mm, size, templateId, uid,
            waitMs: fillBots ? (waitMs ?? hostWaitMs) : waitMs,
            fillBots: fillBots);
      } else {
        _guestWait(c, room, uid, timeoutMs: waitMs);
      }
    } catch (e, st) {
      BattleService.lastError = '$e';
      _logDb('match', logPath, e, st);
      if (!c.isCompleted) c.complete(null);
    }
    return c.future;
  }

  Future<void> _closeOpenRoom(DatabaseReference mm, String roomId) async {
    try {
      await _logged(
        'runTransaction',
        mm.path,
        mm.runTransaction((cur) {
          // Empty local cache: no-op write so the server re-runs with real data.
          if (cur == null) return Transaction.success(null);
          if (cur is Map && cur['roomId'] == roomId) {
            return Transaction.success(null);
          }
          return Transaction.abort();
        }),
      ).timeout(const Duration(seconds: 6));
    } catch (e, st) {
      _logDb('runTransaction', mm.path, e, st);
    }
  }

  /// Keeps a public room joinable while it waits for real players.
  Future<void> _touchOpenRoom(DatabaseReference mm, String roomId) async {
    try {
      await _logged(
        'runTransaction',
        mm.path,
        mm.runTransaction((cur) {
          if (cur is Map && cur['roomId'] == roomId) {
            return Transaction.success({
              'roomId': roomId,
              'count': cur['count'],
              'ts': now(),
            });
          }
          return Transaction.abort();
        }),
      ).timeout(const Duration(seconds: 6));
    } catch (e, st) {
      _logDb('runTransaction', mm.path, e, st);
    }
  }

  void _hostWait(Completer<MatchInfo?> c, DatabaseReference room,
      DatabaseReference mm, int size, String templateId, String uid,
      {required int? waitMs, required bool fillBots}) {
    var started = false;
    Future<void> start(Map players) async {
      if (started || !identical(_pending, c) || c.isCompleted) return;
      final bySeat = <int, BattlePlayer>{};
      for (final p in players.values) {
        if (p is Map && p['bot'] != true) {
          final bp = BattlePlayer.fromMap(p);
          if (bp.seat >= 0 && bp.seat < size) bySeat[bp.seat] = bp;
        }
      }
      if (!fillBots) {
        for (var s = 0; s < size; s++) {
          if (!bySeat.containsKey(s)) return;
        }
      }
      started = true;
      _clearSubs();
      try {
        await _closeOpenRoom(mm, room.key!);

        // Online 2-player, 4-player, and Draw Together never invent a
        // computer. A missing seat means the match does not start.
        if (!fillBots && bySeat.length < size) return;
        final rnd = math.Random(stableHash(room.key!));
        final list = <BattlePlayer>[
          for (var s = 0; s < size; s++)
            if (bySeat[s] != null)
              bySeat[s]!
            else
              BattlePlayer(
                  id: 'bot$s',
                  seat: s,
                  name: botName(rnd.nextInt(100000)),
                  avatar: rnd.nextInt(12),
                  bot: true),
        ];
        if (list.any((p) => p.bot) && !fillBots) return;
        final startAt = now() + 1500;
        await _logged(
          'set',
          'rooms/${room.key}/meta',
          room.child('meta').set({
            'status': 'started',
            'tpl': templateId,
            'size': size,
            'startAt': startAt,
            'players': {for (final p in list) 's${p.seat}': p.toMap()},
          }),
        ).timeout(const Duration(seconds: 6));
        if (!identical(_pending, c)) return;
        _finish(MatchInfo(
          roomId: room.key!,
          templateId: templateId,
          size: size,
          mySeat: 0,
          players: list,
          startAt: startAt,
          online: true,
        ));
      } catch (e, st) {
        _logDb('set', 'rooms/${room.key}/meta', e, st);
        if (identical(_pending, c)) _finish(null);
      }
    }

    Map latest = {};
    _subs.add(_observe('rooms/${room.key}/players', room.child('players').onValue)
        .listen((ev) {
      if (!identical(_pending, c)) return;
      final v = ev.snapshot.value;
      latest = v is Map ? v : {};
      if (latest.length >= size) start(latest);
    }));
    // Public 2- and 4-player rooms with no time limit stay open until full.
    final invite = !fillBots &&
        waitMs != null &&
        !_queue!.startsWith('dt_code_');
    if (invite) _inviteOnline();
    // Refresh the queue timestamp so a friend can still join near the end
    // of the wait. A stale timestamp looks like "no room".
    if (!fillBots) {
      var ticks = 0;
      _inviteTimer = Timer.periodic(const Duration(seconds: 2), (_) {
        ticks++;
        if (ticks % 3 == 0) {
          final id = room.key;
          if (id != null) _touchOpenRoom(mm, id);
        }
        if (invite) _inviteOnline();
      });
    }
    if (waitMs == null) return;
    _timer = Timer(Duration(milliseconds: waitMs), () {
      if (!fillBots && latest.length < size) {
        // Private room and the friend never came: close it.
        if (!identical(_pending, c)) return;
        _finish(null);
        _logged('set', 'rooms/${room.key}/meta',
                room.child('meta').set({'status': 'cancelled'}))
            .catchError((Object _) {});
        _logged('remove', 'rooms/${room.key}/players/$uid',
                room.child('players/$uid').remove())
            .catchError((Object _) {});
        _closeOpenRoom(mm, room.key!);
        return;
      }
      if (fillBots) {
        start(latest.isEmpty
            ? {
                uid: {'id': uid, 'seat': 0, 'name': 'You', 'avatar': 0}
              }
            : latest);
      }
    });
  }

  void _guestWait(Completer<MatchInfo?> c, DatabaseReference room, String uid,
      {int? timeoutMs}) {
    var sawHost = false;
    _subs.add(_observe('rooms/${room.key}/players', room.child('players').onValue)
        .listen((ev) {
      if (!identical(_pending, c)) return;
      final v = ev.snapshot.value;
      final map = v is Map ? v : const {};
      var hasHost = false;
      for (final p in map.values) {
        if (p is Map && (p['seat'] as num?)?.toInt() == 0) hasHost = true;
      }
      if (hasHost) {
        sawHost = true;
      } else if (sawHost) {
        _logged('remove', 'rooms/${room.key}/players/$uid',
                room.child('players/$uid').remove())
            .catchError((Object _) {});
        _finish(null);
      }
    }));
    _subs.add(_observe('rooms/${room.key}/meta', room.child('meta').onValue)
        .listen((ev) {
      if (!identical(_pending, c)) return;
      final v = ev.snapshot.value;
      if (v is! Map) return;
      if (v['status'] == 'cancelled') {
        _finish(null); // host left before the start
        return;
      }
      if (v['status'] != 'started') return;
      final pm = v['players'];
      final list = <BattlePlayer>[];
      if (pm is Map) {
        for (final p in pm.values) {
          if (p is Map) list.add(BattlePlayer.fromMap(p));
        }
      }
      list.sort((a, b) => a.seat.compareTo(b.seat));
      final me = list.where((p) => p.id == uid);
      if (me.isEmpty) {
        _finish(null); // room started without us
        return;
      }
      _finish(MatchInfo(
        roomId: room.key!,
        templateId: '${v['tpl']}',
        size: (v['size'] as num?)?.toInt() ?? list.length,
        mySeat: me.first.seat,
        players: list,
        startAt: (v['startAt'] as num?)?.toInt() ?? now(),
        online: true,
      ));
    }));
    if (timeoutMs != null) {
      _timer = Timer(Duration(milliseconds: timeoutMs), () {
        if (!identical(_pending, c)) return;
        _logged('remove', 'rooms/${room.key}/players/$uid',
                room.child('players/$uid').remove())
            .catchError((Object _) {});
        _finish(null);
      });
    }
  }

  @override
  Future<void> cancelSearch() async {
    final roomId = _roomId;
    final uid = _uid;
    final wasHost = _isHost;
    _finish(null);
    if (roomId == null || uid == null) return;
    try {
      await _logged('remove', 'rooms/$roomId/players/$uid',
          _db.ref('rooms/$roomId/players/$uid').remove());
      if (wasHost) {
        // Close the open room. Waiting guests leave and search again.
        await _logged('set', 'rooms/$roomId/meta',
            _db.ref('rooms/$roomId/meta').set({'status': 'cancelled'}));
        for (final q in ['p2', 'p4', if (_queue != null) _queue!]) {
          await _closeOpenRoom(_db.ref('matchmaking/$q'), roomId);
        }
      }
    } catch (e, st) {
      _logDb('cancel', 'rooms/$roomId', e, st);
    }
    releaseOnline();
  }

  /// Asks other phones that are open anywhere in the app to join this room.
  Future<void> _inviteOnline() async {
    final queue = _queue;
    final roomId = _roomId;
    final uid = _uid;
    if (queue == null || roomId == null || uid == null) return;
    if (queue.startsWith('dt_code_')) return;
    try {
      final snap = await _logged(
          'get', 'matchmaking/online', _db.ref('matchmaking/online').get());
      final raw = snap.value;
      if (raw is! Map) return;
      final freshAfter = now() - 40000;
      final ids = <String>[];
      raw.forEach((k, v) {
        if ('$k' == uid || v is! Map) return;
        final ts = (v['ts'] as num?)?.toInt() ?? 0;
        if (ts < freshAfter) return;
        if ('${v['status'] ?? 'idle'}' != 'idle') return;
        final inv = v['invite'];
        if (inv is Map) {
          final its = (inv['ts'] as num?)?.toInt() ?? 0;
          if (now() - its < 15000) return;
        }
        ids.add('$k');
      });
      ids.shuffle();
      final mode = queue.startsWith('dt') ? 'dt' : 'battle';
      final size = queue == 'p4' ? 4 : 2;
      var sent = 0;
      for (final id in ids) {
        if (sent >= size - 1) break;
        await _logged(
            'set',
            'matchmaking/online/$id/invite',
            _db.ref('matchmaking/online/$id/invite').set({
          'queue': queue,
          'mode': mode,
          'size': size,
          'tpl': _queueTemplate ?? '',
          'roomId': roomId,
          'ts': now(),
        }));
        sent++;
      }
    } catch (e, st) {
      _logDb('set', 'matchmaking/online', e, st);
    }
  }

  String? _queueTemplate;

  void _loadCountry() {
    _countryOnce ??= () async {
      final hit = await detectPlayerCountry();
      if (hit == null) return;
      final changed = hit.code != _country || hit.name != _countryName;
      _country = hit.code;
      _countryName = hit.name;
      if (changed && _uid != null) await _writePresence();
    }();
  }

  Future<void> _writePresence() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final ref = _db.ref('matchmaking/online/$uid');
      await _logged(
        'update',
        'matchmaking/online/$uid',
        ref.update({
          'name': _presenceName,
          'avatar': _presenceAvatar,
          'status': _status,
          'hidden': _hidden,
          if (_country.length == 2) 'country': _country,
          if (_country.length == 2) 'countryCode': _country,
          if (_countryName.isNotEmpty) 'countryName': _countryName,
          if (_lx != null) 'x': _lx,
          if (_ly != null) 'y': _ly,
          'ts': now(),
        }),
      );
      if (!_disconnectArmed) {
        _disconnectArmed = true;
        await _logged('onDisconnect', 'matchmaking/online/$uid',
            ref.onDisconnect().remove());
      }
    } catch (e, st) {
      _logDb('update', 'matchmaking/online/$uid', e, st);
    }
  }

  @override
  Future<void> pulseOnline({
    required String name,
    required int avatar,
    required bool foreground,
  }) async {
    _presenceName = name;
    _presenceAvatar = avatar;
    if (!_held) _status = foreground ? 'idle' : 'away';
    await _writePresence();
  }

  @override
  Future<void> holdOnline(String status) async {
    _held = true;
    _status = status;
    await _writePresence();
  }

  @override
  Future<void> releaseOnline() async {
    _held = false;
    _status = 'idle';
    await _writePresence();
  }

  @override
  Stream<Map<String, dynamic>?> watchInvite() {
    final uid = _uid;
    if (uid == null) return const Stream.empty();
    final path = 'matchmaking/online/$uid/invite';
    final stream = _observe(path, _db.ref(path).onValue).map((ev) {
      final v = ev.snapshot.value;
      if (v is! Map) return null;
      return <String, dynamic>{
        for (final e in v.entries) '${e.key}': e.value,
      };
    });
    return stream;
  }

  @override
  Future<void> clearInvite() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      await _logged('remove', 'matchmaking/online/$uid/invite',
          _db.ref('matchmaking/online/$uid/invite').remove());
    } catch (e, st) {
      _logDb('remove', 'matchmaking/online/$uid/invite', e, st);
    }
  }

  // ------------------------------------------------------------ social
  @override
  String? get myUid => _uid;

  @override
  Future<void> setLobbyVisible(bool visible) async {
    _hidden = !visible;
    await _writePresence();
  }

  @override
  Future<void> moveInLobby(double x, double y) async {
    _lx = x.clamp(0.0, 1.0);
    _ly = y.clamp(0.0, 1.0);
    await _writePresence();
  }

  @override
  Stream<List<OnlineUser>> watchOnline() {
    return _observe('matchmaking/online', _db.ref('matchmaking/online').onValue)
        .map((ev) {
      final raw = ev.snapshot.value;
      final out = <(int, OnlineUser)>[];
      if (raw is Map) {
        final freshAfter = now() - 30000;
        raw.forEach((k, v) {
          if (v is! Map) return;
          final ts = (v['ts'] as num?)?.toInt() ?? 0;
          if (ts < freshAfter || v['hidden'] == true) return;
          final name = '${v['name'] ?? ''}'.trim();
          final code = '${v['countryCode'] ?? v['country'] ?? ''}'.toUpperCase();
          out.add((
            ts,
            OnlineUser(
              uid: '$k',
              name: name.isEmpty ? 'Artist' : name,
              avatar: (v['avatar'] as num?)?.toInt() ?? 0,
              status: '${v['status'] ?? 'idle'}',
              country: code.length == 2 ? code : '',
              countryName: '${v['countryName'] ?? ''}',
              x: (v['x'] as num?)?.toDouble(),
              y: (v['y'] as num?)?.toDouble(),
            )
          ));
        });
      }
      out.sort((a, b) => b.$1.compareTo(a.$1));
      return [for (final e in out.take(60)) e.$2];
    });
  }

  @override
  Future<void> sendGlobalChat(String name, int avatar, String text) async {
    final uid = _uid;
    if (uid == null) return;
    try {
      await _logged(
        'set',
        'rooms/global_lobby/chat',
        _db.ref('rooms/global_lobby/chat').push().set({
          'uid': uid,
          'name': name,
          'avatar': avatar,
          'country': _country,
          if (_country.length == 2) 'countryCode': _country,
          'text': text,
          'ts': now(),
        }),
      );
    } catch (e, st) {
      _logDb('set', 'rooms/global_lobby/chat', e, st);
    }
  }

  @override
  Stream<List<LobbyMessage>> watchGlobalChat() {
    return _observe(
      'rooms/global_lobby/chat',
      _db.ref('rooms/global_lobby/chat').orderByKey().limitToLast(40).onValue,
    ).map((ev) {
      final raw = ev.snapshot.value;
      final out = <LobbyMessage>[];
      if (raw is Map) {
        for (final v in raw.values) {
          if (v is! Map) continue;
          out.add(LobbyMessage(
            uid: '${v['uid'] ?? ''}',
            name: '${v['name'] ?? ''}',
            avatar: (v['avatar'] as num?)?.toInt() ?? 0,
            text: '${v['text'] ?? ''}',
            country: '${v['countryCode'] ?? v['country'] ?? ''}'.toUpperCase(),
            ts: (v['ts'] as num?)?.toInt() ?? 0,
          ));
        }
      }
      out.sort((a, b) => a.ts.compareTo(b.ts));
      return out;
    });
  }

  @override
  Future<void> registerFriendCode(String code, String name, int avatar) async {
    final uid = _uid;
    if (uid == null || code.isEmpty) return;
    try {
      await _logged(
        'set',
        'matchmaking/codes/$code',
        _db.ref('matchmaking/codes/$code').set({
          'uid': uid,
          'name': name,
          'avatar': avatar,
          'ts': now(),
        }),
      );
    } catch (e, st) {
      _logDb('set', 'matchmaking/codes/$code', e, st);
    }
  }

  @override
  Future<(String, String, int)?> lookupFriendCode(String code) async {
    try {
      final path = 'matchmaking/codes/${code.toUpperCase()}';
      final snap = await _logged('get', path, _db.ref(path).get())
          .timeout(const Duration(seconds: 6));
      final v = snap.value;
      if (v is! Map) return null;
      final uid = '${v['uid'] ?? ''}';
      if (uid.isEmpty) return null;
      return (uid, '${v['name'] ?? ''}', (v['avatar'] as num?)?.toInt() ?? 0);
    } catch (e, st) {
      _logDb('get', 'matchmaking/codes/${code.toUpperCase()}', e, st);
      return null;
    }
  }

  @override
  Future<bool> sendFriendInvite(String toUid,
      {required String code,
      required String templateId,
      required String name,
      required int avatar}) async {
    if (toUid.isEmpty || toUid == _uid) return false;
    try {
      await _logged(
          'set',
          'matchmaking/online/$toUid/invite',
          _db.ref('matchmaking/online/$toUid/invite').set({
        'type': 'friend',
        'queue': 'dt_code_$code',
        'code': code,
        'mode': 'dt',
        'size': 2,
        'tpl': templateId,
        'from': name,
        'fromAvatar': avatar,
        'ts': now(),
      }));
      return true;
    } catch (e, st) {
      _logDb('set', 'matchmaking/online/$toUid/invite', e, st);
      return false;
    }
  }

  @override
  Future<void> sendContentRequest(String style, String note) async {
    try {
      await _logged(
        'set',
        'rooms/_requests/chat',
        _db.ref('rooms/_requests/chat').push().set({
          'uid': _uid ?? '',
          'style': style,
          'note': note,
          'ts': now(),
        }),
      );
    } catch (e, st) {
      _logDb('set', 'rooms/_requests/chat', e, st);
    }
  }

  // ------------------------------------------------------------ room events
  @override
  Future<void> sendRoomEvent(String roomId, Map<String, dynamic> event) async {
    try {
      await _logged(
        'set',
        'rooms/$roomId/events',
        _db.ref('rooms/$roomId/events').push().set({...event, 'ts': now()}),
      );
    } catch (e, st) {
      _logDb('set', 'rooms/$roomId/events', e, st);
    }
  }

  @override
  Stream<Map<String, dynamic>> watchRoomEvents(String roomId) {
    final start = now();
    return _observe('rooms/$roomId/events', _db.ref('rooms/$roomId/events').onChildAdded)
        .where((ev) {
      final v = ev.snapshot.value;
      return v is Map && ((v['ts'] as num?)?.toInt() ?? 0) >= start - 2000;
    }).map((ev) {
      final v = ev.snapshot.value as Map;
      return <String, dynamic>{for (final e in v.entries) '${e.key}': e.value};
    });
  }

  // ------------------------------------------------------------ chat
  @override
  Future<void> sendChat(String roomId, int seat, String text) async {
    try {
      await _logged(
        'set',
        'rooms/$roomId/chat',
        _db.ref('rooms/$roomId/chat').push().set({
          'seat': seat,
          'text': text,
          'ts': now(),
        }),
      );
    } catch (e, st) {
      _logDb('set', 'rooms/$roomId/chat', e, st);
    }
  }

  @override
  Stream<(int, String)> watchChat(String roomId) {
    final start = now();
    return _observe('rooms/$roomId/chat', _db.ref('rooms/$roomId/chat').onChildAdded)
        .where((ev) {
      final v = ev.snapshot.value;
      return v is Map && ((v['ts'] as num?)?.toInt() ?? 0) >= start - 2000;
    }).map((ev) {
      final v = ev.snapshot.value as Map;
      return ((v['seat'] as num?)?.toInt() ?? 0, '${v['text'] ?? ''}');
    });
  }

  // ------------------------------------------------------------ live sync
  @override
  Stream<Map<int, SeatState>> watchRoom(String roomId) {
    return _observe('rooms/$roomId/live', _db.ref('rooms/$roomId/live').onValue)
        .map((ev) {
      final out = <int, SeatState>{};
      final v = ev.snapshot.value;
      if (v is! Map) return out;
      v.forEach((k, val) {
        final key = '$k';
        if (!key.startsWith('s') || val is! Map) return;
        final seat = int.tryParse(key.substring(1));
        if (seat == null) return;
        final st = SeatState();
        final strokes = val['strokes'];
        if (strokes is Map) {
          final keys = strokes.keys.map((e) => '$e').toList()..sort();
          for (final sk in keys) {
            final s = BStroke.decode('${strokes[sk]}');
            if (s != null) st.strokes.add(s);
          }
        }
        final state = val['state'];
        if (state is Map) {
          st.step = (state['step'] as num?)?.toInt() ?? 0;
          st.progress =
              ((state['prog'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
          st.finished = state['fin'] == true;
          st.left = state['left'] == true;
          st.accuracy = (state['acc'] as num?)?.toDouble() ?? 0;
          st.finishedAt = (state['finAt'] as num?)?.toInt() ?? 0;
        }
        out[seat] = st;
      });
      return out;
    });
  }

  @override
  Future<void> sendStroke(String roomId, int seat, BStroke stroke) async {
    try {
      await _logged(
        'set',
        'rooms/$roomId/live/s$seat/strokes',
        _db.ref('rooms/$roomId/live/s$seat/strokes').push().set(stroke.encode()),
      );
    } catch (e, st) {
      _logDb('set', 'rooms/$roomId/live/s$seat/strokes', e, st);
    }
  }

  @override
  Future<void> removeLastStroke(String roomId, int seat) async {
    try {
      final ref = _db.ref('rooms/$roomId/live/s$seat/strokes');
      final snap = await _logged(
          'get', ref.path, ref.orderByKey().limitToLast(1).get());
      final v = snap.value;
      if (v is Map && v.isNotEmpty) {
        await _logged('remove', '${ref.path}/${v.keys.first}',
            ref.child('${v.keys.first}').remove());
      }
    } catch (e, st) {
      _logDb('get', 'rooms/$roomId/live/s$seat/strokes', e, st);
    }
  }

  @override
  Future<void> setStrokes(
      String roomId, int seat, List<BStroke> strokes) async {
    try {
      // Keys like "!00003" sort before later push() ids, keeping order.
      await _logged(
        'set',
        'rooms/$roomId/live/s$seat/strokes',
        _db.ref('rooms/$roomId/live/s$seat/strokes').set({
          for (var i = 0; i < strokes.length; i++)
            '!${i.toString().padLeft(5, '0')}': strokes[i].encode(),
        }),
      );
    } catch (e, st) {
      _logDb('set', 'rooms/$roomId/live/s$seat/strokes', e, st);
    }
  }

  @override
  Future<void> sendState(String roomId, int seat, SeatState state) async {
    try {
      final ref = _db.ref('rooms/$roomId/live/s$seat/state');
      await _logged(
        'set',
        'rooms/$roomId/live/s$seat/state',
        ref.set({
          'step': state.step,
          'prog': double.parse(state.progress.toStringAsFixed(3)),
          'fin': state.finished,
          'acc': state.accuracy,
          'finAt': state.finishedAt,
          'left': state.left,
        }),
      );
      // Register the "left" marker once per room/seat (state is sent often).
      if (_disconnectSet.add('$roomId/$seat')) {
        await _logged('onDisconnect', 'rooms/$roomId/live/s$seat/state',
            ref.onDisconnect().update({'left': true}));
      }
    } catch (e, st) {
      _logDb('set', 'rooms/$roomId/live/s$seat/state', e, st);
    }
  }

  final Set<String> _disconnectSet = {};

  @override
  Future<void> leave(String roomId, int seat) async {
    try {
      await _logged(
        'update',
        'rooms/$roomId/live/s$seat/state',
        _db.ref('rooms/$roomId/live/s$seat/state').update({'left': true}),
      );
    } catch (e, st) {
      _logDb('update', 'rooms/$roomId/live/s$seat/state', e, st);
    }
  }

  String? get _signedIn => FirebaseAuth.instance.currentUser?.uid ?? _uid;
  bool _infoConnected = true;

  @override
  Future<void> markPlayerConnected(String roomId) async {
    final uid = _signedIn;
    if (uid == null || roomId.isEmpty) return;
    final ref = _db.ref('rooms/$roomId/players/$uid');
    try {
      await _logged(
          'onDisconnect', '${ref.path}/cancel', ref.onDisconnect().cancel());
    } catch (_) {}
    try {
      await _logged('update', ref.path, ref.update({'connected': true}));
      await _logged(
        'onDisconnect',
        ref.path,
        ref.onDisconnect().update({
          'connected': false,
          'lastSeen': ServerValue.timestamp,
        }),
      );
    } catch (_) {}
  }

  @override
  Future<void> markOpponentLeft(String roomId) async {
    final uid = _signedIn;
    if (uid == null || roomId.isEmpty) return;
    final ref = _db.ref('rooms/$roomId');
    try {
      await _logged(
        'update',
        ref.path,
        ref.update({
          'status': 'ended',
          'endedReason': 'opponent_left',
          'leftByUid': uid,
        }),
      );
    } catch (_) {}
  }

  @override
  Stream<bool> watchConnected() {
    return _observe('.info/connected', _db.ref('.info/connected').onValue)
        .map((ev) {
      _infoConnected = ev.snapshot.value == true;
      return _infoConnected;
    });
  }

  @override
  Future<bool> linkUp() async {
    try {
      final snap = await _logged(
        'get',
        '.info/connected',
        _db.ref('.info/connected').get(),
      );
      _infoConnected = snap.value == true;
    } catch (_) {}
    return _infoConnected;
  }

  @override
  Stream<String> watchRoomEnd(String roomId) {
    return Stream<String>.multi((controller) {
      Future<void> push() async {
        if (controller.isClosed) return;
        final snap = await readRoom(roomId);
        if (!controller.isClosed) controller.add(snap.fate);
      }

      final meta = _observe(
        'rooms/$roomId/meta',
        _db.ref('rooms/$roomId/meta').onValue,
      ).listen((_) => push());
      final status = _observe(
        'rooms/$roomId/status',
        _db.ref('rooms/$roomId/status').onValue,
      ).listen((_) => push());
      controller.onCancel = () async {
        await meta.cancel();
        await status.cancel();
      };
    });
  }

  @override
  Future<RoomSnap> readRoom(String roomId) async {
    if (roomId.isEmpty) return const RoomSnap(fate: 'closed');
    try {
      final metaSnap = await _logged(
        'get',
        'rooms/$roomId/meta',
        _db.ref('rooms/$roomId/meta').get(),
      );
      final statusSnap = await _logged(
        'get',
        'rooms/$roomId/status',
        _db.ref('rooms/$roomId/status').get(),
      );
      final reasonSnap = await _logged(
        'get',
        'rooms/$roomId/endedReason',
        _db.ref('rooms/$roomId/endedReason').get(),
      );
      final whoSnap = await _logged(
        'get',
        'rooms/$roomId/leftByUid',
        _db.ref('rooms/$roomId/leftByUid').get(),
      );
      final status = statusSnap.value;
      final reason = '${reasonSnap.value ?? ''}';
      final who = '${whoSnap.value ?? ''}';
      final uid = _signedIn ?? '';
      if (status == 'ended' &&
          reason == 'opponent_left' &&
          who.isNotEmpty &&
          who != uid) {
        return const RoomSnap(fate: 'opponent_left');
      }
      if (status == 'ended' && reason == 'opponent_left' && who == uid) {
        return const RoomSnap(fate: 'self');
      }
      if (status == 'ended') return const RoomSnap(fate: 'closed');
      final meta = metaSnap.value;
      if (meta is! Map) return const RoomSnap(fate: 'closed');
      if (meta['status'] == 'cancelled' || meta['status'] != 'started') {
        return const RoomSnap(fate: 'closed');
      }
      final match = _matchFromMeta(roomId, meta);
      if (match == null) return const RoomSnap(fate: 'closed');
      return RoomSnap(fate: 'active', match: match);
    } catch (e, st) {
      _logDb('get', 'rooms/$roomId', e, st);
      return const RoomSnap(fate: 'unknown');
    }
  }

  MatchInfo? _matchFromMeta(String roomId, Map meta) {
    final raw = meta['players'];
    if (raw is! Map) return null;
    final players = <BattlePlayer>[];
    for (final v in raw.values) {
      if (v is Map) players.add(BattlePlayer.fromMap(v));
    }
    players.sort((a, b) => a.seat.compareTo(b.seat));
    final uid = _signedIn;
    var mySeat = -1;
    for (final p in players) {
      if (p.id == uid) mySeat = p.seat;
    }
    if (mySeat < 0 || players.isEmpty) return null;
    return MatchInfo(
      roomId: roomId,
      templateId: '${meta['tpl'] ?? ''}',
      size: (meta['size'] as num?)?.toInt() ?? players.length,
      mySeat: mySeat,
      players: players,
      startAt: (meta['startAt'] as num?)?.toInt() ?? now(),
      online: true,
    );
  }
}
