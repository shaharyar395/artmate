import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'sound.dart';

/// Global, persisted app state. Accessed through [AppScope.of].
class AppState extends ChangeNotifier with WidgetsBindingObserver {
  late SharedPreferences _p;

  // Onboarding
  String lang = 'en';
  bool onboarded = false;
  int? ageIndex;
  int? purposeIndex;
  Set<String> interests = {};
  bool askedNotifications = false;

  // Profile
  String username = '';
  int avatarIndex = 0;

  /// Photo picked in onboarding / profile (file name in [docsDir]), or null
  /// to show the emoji avatar [avatarIndex]. Only shown on this phone.
  String? avatarPhoto;

  // Rewards & streak (from the onboarding welcome gift)
  int coins = 0;
  int freezes = 0;
  /// Avatar frames owned ('leaf' = the welcome frame) and the one worn.
  Set<String> frames = {};
  String? frame;
  /// True until the "You got a new frame!" pop-up has been shown.
  bool frameGiftPending = false;
  int streakDays = 0;
  int goalDays = 3;
  /// Day of the last streak update, 'yyyy-mm-dd'.
  String streakLast = '';
  int lessons = 0;

  /// 6-character code friends type to add you (Friend tab).
  String friendCode = '';
  /// Shown to other players in the Global Lobby ("Others can see me").
  bool visibleInLobby = true;

  // Challenges: today's counters (reset each day) and all-time totals.
  String dayKey = '';
  int todayDrawings = 0;
  int todayFriendDraws = 0;
  int todayFriendsAdded = 0;
  int todayShares = 0;
  int totalFriendDraws = 0;
  int totalShares = 0;
  /// Challenge ids already rewarded (today's ids end with the date).
  Set<String> claimed = {};
  /// Day the Lesson of the day bonus was earned.
  String lessonOfDayDone = '';
  /// Players you sent a gift to (ids), for the "Send gifts" big goal.
  Set<String> giftedPlayers = {};
  /// Days in a row you drew with a real friend, and the last such day.
  int friendStreak = 0;
  String friendStreakLast = '';
  /// Friends you added with their friend code ("Bring a new friend").
  int codeFriends = 0;
  /// Trace Art pictures finished at least once (Learn path).
  Set<String> traced = {};
  /// The Learn tab's "Ready to draw?" intro was passed.
  bool learnIntroSeen = false;
  /// People you finished a Draw Together picture with.
  List<Buddy> buddyList = [];
  int get buddies => buddyList.length;

  // Settings
  bool messagesOff = false;
  bool music = true;
  bool soundFx = true;
  bool vibrate = true;

  /// Active Premium subscription (set by PremiumService).
  bool isPremium = false;
  String? premiumPlan;

  /// Finished Trace Art drawings (My album on the profile).
  List<AlbumEntry> album = [];

  /// Seconds spent in the app (ticks only while in foreground).
  final ValueNotifier<int> spentSeconds = ValueNotifier<int>(0);
  Timer? _timer;

  /// App documents folder (album PNGs live here). Resolved at start-up
  /// because the absolute path can change between app updates on iOS.
  String docsDir = '';

  /// Full path of an album entry's PNG, or null.
  String? albumImagePath(AlbumEntry e) {
    final f = e.imagePath;
    if (f == null || docsDir.isEmpty) return null;
    return f.contains('/') ? f : '$docsDir/$f';
  }

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    try {
      docsDir = (await getApplicationDocumentsDirectory()).path;
    } catch (_) {}
    lang = _p.getString('lang') ?? 'en';
    onboarded = _p.getBool('onboarded') ?? false;
    ageIndex = _p.getInt('age');
    purposeIndex = _p.getInt('purpose');
    interests = (_p.getStringList('interests') ?? const []).toSet();
    askedNotifications = _p.getBool('askedNotif') ?? false;
    username = _p.getString('username') ?? '';
    if (username.isEmpty) {
      username = 'Guest_${100 + Random().nextInt(900)}';
      await _p.setString('username', username);
    }
    avatarIndex = _p.getInt('avatar') ?? 0;
    avatarPhoto = _p.getString('avatarPhoto');
    coins = _p.getInt('coins') ?? 0;
    freezes = _p.getInt('freezes') ?? 0;
    frames = (_p.getStringList('frames') ?? const []).toSet();
    frame = _p.getString('frame');
    frameGiftPending = _p.getBool('frameGiftPending') ?? false;
    streakDays = _p.getInt('streakDays') ?? 0;
    goalDays = _p.getInt('goalDays') ?? 3;
    streakLast = _p.getString('streakLast') ?? '';
    lessons = _p.getInt('lessons') ?? 0;
    friendCode = _p.getString('friendCode') ?? '';
    if (friendCode.isEmpty) {
      const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
      final r = Random();
      friendCode =
          List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
      await _p.setString('friendCode', friendCode);
    }
    visibleInLobby = _p.getBool('visibleInLobby') ?? true;
    dayKey = _p.getString('dayKey') ?? '';
    todayDrawings = _p.getInt('todayDrawings') ?? 0;
    todayFriendDraws = _p.getInt('todayFriendDraws') ?? 0;
    todayFriendsAdded = _p.getInt('todayFriendsAdded') ?? 0;
    todayShares = _p.getInt('todayShares') ?? 0;
    totalFriendDraws = _p.getInt('totalFriendDraws') ?? 0;
    totalShares = _p.getInt('totalShares') ?? 0;
    claimed = (_p.getStringList('claimed') ?? const []).toSet();
    lessonOfDayDone = _p.getString('lessonOfDayDone') ?? '';
    giftedPlayers = (_p.getStringList('giftedPlayers') ?? const []).toSet();
    friendStreak = _p.getInt('friendStreak') ?? 0;
    friendStreakLast = _p.getString('friendStreakLast') ?? '';
    codeFriends = _p.getInt('codeFriends') ?? 0;
    traced = (_p.getStringList('traced') ?? const []).toSet();
    learnIntroSeen = _p.getBool('learnIntroSeen') ?? false;
    _rollDay();
    buddyList = [
      for (final raw in _p.getStringList('buddyList') ?? const <String>[])
        if (Buddy.tryParse(raw) != null) Buddy.tryParse(raw)!
    ];
    messagesOff = _p.getBool('messagesOff') ?? false;
    music = _p.getBool('music') ?? true;
    soundFx = _p.getBool('soundFx') ?? true;
    vibrate = _p.getBool('vibrate') ?? true;
    spentSeconds.value = _p.getInt('spent') ?? 0;
    isPremium = _p.getBool('premium') ?? false;
    premiumPlan = _p.getString('premiumPlan');
    album = [
      for (final raw in _p.getStringList('album') ?? const <String>[])
        if (AlbumEntry.tryParse(raw) != null) AlbumEntry.tryParse(raw)!
    ];
  }

  // ---------------------------------------------------------------- tracking
  void startTracking() {
    WidgetsBinding.instance.addObserver(this);
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      spentSeconds.value++;
      if (spentSeconds.value % 10 == 0) {
        _p.setInt('spent', spentSeconds.value);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startTimer();
      Sound.instance.onForeground();
      refreshDay();
    } else {
      if (state == AppLifecycleState.paused ||
          state == AppLifecycleState.hidden ||
          state == AppLifecycleState.detached) {
        Sound.instance.onBackground();
      }
      _timer?.cancel();
      _timer = null;
      _p.setInt('spent', spentSeconds.value);
    }
  }

  // ---------------------------------------------------------------- feedback
  /// Call on every button tap: honours the Sound Fx and Vibrate settings.
  void tap([Sfx sound = Sfx.tap]) {
    Sound.instance.play(sound);
    if (vibrate) HapticFeedback.lightImpact();
  }

  // ---------------------------------------------------------------- setters
  void setLang(String code) {
    lang = code;
    _p.setString('lang', code);
    notifyListeners();
  }

  void setAge(int i) {
    ageIndex = i;
    _p.setInt('age', i);
    notifyListeners();
  }

  void setPurpose(int i) {
    purposeIndex = i;
    _p.setInt('purpose', i);
    notifyListeners();
  }

  void setInterests(Set<String> v) {
    interests = v;
    _p.setStringList('interests', v.toList());
    notifyListeners();
  }

  void completeOnboarding() {
    onboarded = true;
    _p.setBool('onboarded', true);
    notifyListeners();
  }

  void markAskedNotifications() {
    askedNotifications = true;
    _p.setBool('askedNotif', true);
  }

  /// Called when a Trace Art drawing is finished. Unlocks levels over time.
  void completeLesson() {
    lessons++;
    _p.setInt('lessons', lessons);
    touchStreak();
    // Challenge "Finish a drawing": 10 coins for every finished drawing.
    _rollDay();
    todayDrawings++;
    _p.setInt('todayDrawings', todayDrawings);
    addCoins(10);
    notifyListeners();
  }

  // ---------------------------------------------------------------- challenges
  /// Starts a new day of challenges when the date changed.
  void _rollDay() {
    final today = _day(DateTime.now());
    if (dayKey == today) return;
    dayKey = today;
    todayDrawings = 0;
    todayFriendDraws = 0;
    todayFriendsAdded = 0;
    todayShares = 0;
    // Keep only the big-goal claims.
    claimed = claimed.where((c) => c.startsWith('big_')).toSet();
    _p.setString('dayKey', dayKey);
    _p.setInt('todayDrawings', 0);
    _p.setInt('todayFriendDraws', 0);
    _p.setInt('todayFriendsAdded', 0);
    _p.setInt('todayShares', 0);
    _p.setStringList('claimed', claimed.toList());
  }

  /// Call when the app comes back so the daily challenges reset at midnight.
  void refreshDay() {
    final before = dayKey;
    _rollDay();
    if (before != dayKey) notifyListeners();
  }

  void addCoins(int n) {
    coins += n;
    _p.setInt('coins', coins);
    notifyListeners();
  }

  /// A Draw Together or Art Battle round with a real person finished.
  void noteFriendDraw() {
    _rollDay();
    todayFriendDraws++;
    totalFriendDraws++;
    final today = _day(DateTime.now());
    if (friendStreakLast != today) {
      final y = DateTime.now().subtract(const Duration(days: 1));
      friendStreak = friendStreakLast == _day(y) ? friendStreak + 1 : 1;
      friendStreakLast = today;
      _p.setInt('friendStreak', friendStreak);
      _p.setString('friendStreakLast', friendStreakLast);
    }
    _p.setInt('todayFriendDraws', todayFriendDraws);
    _p.setInt('totalFriendDraws', totalFriendDraws);
    notifyListeners();
  }

  /// A drawing was shared from a result page.
  void noteShare() {
    _rollDay();
    todayShares++;
    totalShares++;
    _p.setInt('todayShares', todayShares);
    _p.setInt('totalShares', totalShares);
    notifyListeners();
  }

  bool isClaimed(String id) => claimed.contains(id);

  /// Today's date as yyyy-mm-dd.
  String get todayKey => _day(DateTime.now());

  /// Gives a challenge reward once.
  void claim(String id, int reward) {
    if (claimed.contains(id)) return;
    claimed.add(id);
    _p.setStringList('claimed', claimed.toList());
    addCoins(reward);
  }

  /// Lesson of the day: +100 coins the first time it is finished today.
  bool completeLessonOfDay(String itemId, String todaysItemId) {
    final today = _day(DateTime.now());
    if (itemId != todaysItemId || lessonOfDayDone == today) return false;
    lessonOfDayDone = today;
    _p.setString('lessonOfDayDone', today);
    addCoins(100);
    return true;
  }

  void setVisibleInLobby(bool v) {
    visibleInLobby = v;
    _p.setBool('visibleInLobby', v);
    notifyListeners();
  }

  // ---------------------------------------------------------------- rewards
  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Counts today in the streak (once per day). A missed day uses a freeze
  /// if there is one, otherwise the streak starts again at 1.
  void touchStreak() {
    final now = DateTime.now();
    final today = _day(now);
    if (streakLast == today) return;
    final yesterday = _day(now.subtract(const Duration(days: 1)));
    final dayBefore = _day(now.subtract(const Duration(days: 2)));
    if (streakLast == yesterday) {
      streakDays++;
    } else if (streakLast == dayBefore && freezes > 0) {
      freezes--;
      _p.setInt('freezes', freezes);
      streakDays++;
    } else {
      streakDays = 1;
    }
    streakLast = today;
    _p.setInt('streakDays', streakDays);
    _p.setString('streakLast', streakLast);
    notifyListeners();
  }

  /// Onboarding welcome gift: 1,000 coins, 3 freezes and the leaf frame.
  void claimWelcomeGift() {
    coins += 1000;
    freezes += 3;
    frames.add('leaf');
    frameGiftPending = true;
    _p.setInt('coins', coins);
    _p.setInt('freezes', freezes);
    _p.setStringList('frames', frames.toList());
    _p.setBool('frameGiftPending', true);
    notifyListeners();
  }

  void setGoalDays(int d) {
    goalDays = d;
    _p.setInt('goalDays', d);
    notifyListeners();
  }

  /// Pays [n] coins. False (and nothing paid) when there are not enough.
  bool spendCoins(int n) {
    if (coins < n) return false;
    coins -= n;
    _p.setInt('coins', coins);
    notifyListeners();
    return true;
  }

  /// A frame received as a gift (or bought).
  void addFrame(String id) {
    frames.add(id);
    _p.setStringList('frames', frames.toList());
    notifyListeners();
  }

  void noteGiftSent(String playerId) {
    if (giftedPlayers.add(playerId)) {
      _p.setStringList('giftedPlayers', giftedPlayers.toList());
    }
    notifyListeners();
  }

  /// Friend streak that still counts (today or yesterday was a friend day).
  int get liveFriendStreak {
    final y = _day(DateTime.now().subtract(const Duration(days: 1)));
    return friendStreakLast == todayKey || friendStreakLast == y
        ? friendStreak
        : 0;
  }

  void noteCodeFriend() {
    codeFriends++;
    _p.setInt('codeFriends', codeFriends);
    notifyListeners();
  }

  /// A Trace Art picture was finished (unlocks the next lesson on its path).
  void markTraced(String itemId) {
    if (traced.add(itemId)) _p.setStringList('traced', traced.toList());
    notifyListeners();
  }

  void setLearnIntroSeen() {
    learnIntroSeen = true;
    _p.setBool('learnIntroSeen', true);
    notifyListeners();
  }

  /// Wear a frame (null = no frame).
  void setFrame(String? f) {
    frame = f;
    if (f == null) {
      _p.remove('frame');
    } else {
      _p.setString('frame', f);
    }
    notifyListeners();
  }

  void markFrameGiftSeen() {
    frameGiftPending = false;
    _p.setBool('frameGiftPending', false);
  }

  /// Full path of the avatar photo, or null.
  String? get avatarPhotoPath {
    final f = avatarPhoto;
    if (f == null || docsDir.isEmpty) return null;
    return '$docsDir/$f';
  }

  void setAvatarPhoto(String? fileName) {
    avatarPhoto = fileName;
    if (fileName == null) {
      _p.remove('avatarPhoto');
    } else {
      _p.setString('avatarPhoto', fileName);
    }
    notifyListeners();
  }

  void addToAlbum(String itemId, List<String> strokes, {String? imagePath}) {
    album.add(AlbumEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      itemId: itemId,
      strokes: strokes,
      createdAt: DateTime.now().millisecondsSinceEpoch,
      imagePath: imagePath,
    ));
    _saveAlbum();
  }

  void toggleFavorite(String id) {
    for (final e in album) {
      if (e.id == id) e.favorite = !e.favorite;
    }
    _saveAlbum();
  }

  void deleteFromAlbum(String id) {
    for (final e in album.where((e) => e.id == id)) {
      final path = albumImagePath(e);
      if (path != null) {
        try {
          File(path).deleteSync();
        } catch (_) {}
      }
    }
    album.removeWhere((e) => e.id == id);
    _saveAlbum();
  }

  void _saveAlbum() {
    _p.setStringList('album', album.map((e) => e.toJson()).toList());
    notifyListeners();
  }

  /// Adds (or refreshes) a drawing buddy after a finished Draw Together.
  void addBuddy(String id, String name, int avatar) {
    if (!buddyList.any((b) => b.id == id)) {
      _rollDay();
      todayFriendsAdded++;
      _p.setInt('todayFriendsAdded', todayFriendsAdded);
    }
    buddyList.removeWhere((b) => b.id == id);
    buddyList.insert(
        0,
        Buddy(
            id: id,
            name: name,
            avatar: avatar,
            lastDrawn: DateTime.now().millisecondsSinceEpoch));
    _p.setStringList('buddyList', buddyList.map((b) => b.toJson()).toList());
    notifyListeners();
  }

  void setUsername(String v) {
    username = v;
    _p.setString('username', v);
    notifyListeners();
  }

  void setAvatar(int i) {
    avatarIndex = i;
    avatarPhoto = null;
    _p.remove('avatarPhoto');
    _p.setInt('avatar', i);
    notifyListeners();
  }

  void setMessagesOff(bool v) {
    messagesOff = v;
    _p.setBool('messagesOff', v);
    notifyListeners();
  }

  void setMusic(bool v) {
    music = v;
    _p.setBool('music', v);
    Sound.instance.setMusicOn(v);
    notifyListeners();
  }

  void setSoundFx(bool v) {
    soundFx = v;
    _p.setBool('soundFx', v);
    Sound.instance.setSfxOn(v);
    notifyListeners();
  }

  void setPremium(bool v, {String? plan}) {
    isPremium = v;
    premiumPlan = v ? plan : null;
    _p.setBool('premium', v);
    if (plan != null && v) {
      _p.setString('premiumPlan', plan);
    } else {
      _p.remove('premiumPlan');
    }
    notifyListeners();
  }

  void setVibrate(bool v) {
    vibrate = v;
    _p.setBool('vibrate', v);
    notifyListeners();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Read without subscribing to rebuilds (use inside callbacks).
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

String formatDuration(int totalSeconds) {
  final h = totalSeconds ~/ 3600;
  final m = (totalSeconds % 3600) ~/ 60;
  final s = totalSeconds % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(h)}:${two(m)}:${two(s)}';
}

/// One saved drawing. [strokes] are encoded BStroke strings.
class AlbumEntry {
  AlbumEntry({
    required this.id,
    required this.itemId,
    required this.strokes,
    required this.createdAt,
    this.favorite = false,
    this.imagePath,
  });

  final String id;
  final String itemId;
  final List<String> strokes;
  final int createdAt;
  bool favorite;

  /// PNG of the finished picture (Trace Art), if saved.
  final String? imagePath;

  String toJson() => jsonEncode({
        'id': id,
        'item': itemId,
        'strokes': strokes,
        'at': createdAt,
        'fav': favorite,
        if (imagePath != null) 'img': imagePath,
      });

  static AlbumEntry? tryParse(String raw) {
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return AlbumEntry(
        id: '${m['id']}',
        itemId: '${m['item']}',
        strokes: (m['strokes'] as List).map((e) => '$e').toList(),
        createdAt: (m['at'] as num).toInt(),
        favorite: m['fav'] == true,
        imagePath: m['img'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

class Buddy {
  Buddy(
      {required this.id,
      required this.name,
      required this.avatar,
      required this.lastDrawn});
  final String id;
  final String name;
  final int avatar;
  final int lastDrawn;

  String toJson() =>
      jsonEncode({'id': id, 'name': name, 'avatar': avatar, 'at': lastDrawn});

  static Buddy? tryParse(String raw) {
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return Buddy(
          id: '${m['id']}',
          name: '${m['name']}',
          avatar: (m['avatar'] as num).toInt(),
          lastDrawn: (m['at'] as num).toInt());
    } catch (_) {
      return null;
    }
  }
}
