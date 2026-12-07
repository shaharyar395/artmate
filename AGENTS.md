# Sketchmate — project guide for AI assistants (Cursor, etc.)

**This is a Flutter app (Dart)**, one codebase for **Android and iOS**.

- Flutter 3.22+ / Dart 3.4+ (records and patterns are used).
- Entry point: `lib/main.dart`. Dependencies: `pubspec.yaml`. The Dart package name is `draw_together` (internal; imports inside `lib/` are relative).
- App name **Sketchmate**. Android package: `com.mob.sketchmate.app.artworkout.learn.how.to.draw.drawing.draw.drawing.paint`.
- Firebase project `artmate-photo-sketch`: `android/app/google-services.json`. Realtime Database URL is in `lib/core/app_config.dart`.
- This project may contain work added after the original zip (for example AdMob via `google_mobile_ads`, privacy policy, Firebase plugin setup). **Keep it**; never replace the project with an older zip.

## iOS status
- If there is no `ios/` folder, iOS has not been set up yet. Follow `IOS_SETUP.md` (it starts with `flutter create --platforms ios .`, which only adds missing files).
- iOS can only be *built* on a Mac with Xcode; the `ios/` folder can be created and edited on Windows.

## Folder map
- `lib/core/`: app state (`app_state.dart`, InheritedNotifier `AppScope`), config (`app_config.dart`), theme, translations (`strings.dart`, 8 languages, `tr(context, key)`), sound, Trace Art data/steps (`trace_*.dart`), Draw Together catalog (`dt_catalog.dart`).
- `lib/screens/`: all pages. Includes `battle/` (Art Battle) and `dt/` (Draw Together: start pop-up, lobby, finding page, game, chat, result, join room).
- `lib/battle/`: matchmaking and live sync (`battle_service.dart`: offline bots or Firebase), Art Battle art and bots.
- `lib/dt/`: Draw Together session (partner state, chat log and filter, bots).
- `lib/premium/`: in_app_purchase subscriptions.
- `lib/widgets/`: shared widgets (common, draw kit, celebration).
- `assets/`: images (optional overrides) and audio (mp3).
- `tools/`: Python helpers that generated art and audio (not part of the build).

## Ads (AdMob, `google_mobile_ads`) — updated 2026-11-30
- Code: `lib/ads/ads.dart`. IDs: `lib/core/app_config.dart`. `AppConfig.forceTestAds` is **false**. `AndroidManifest.xml` `com.google.android.gms.ads.APPLICATION_ID` is the live id `ca-app-pub-9297250663056879~2541710847`. Do not put Google's sample app id or sample units back.
- Only three placements: one app-open ad when the lobby first opens (`LobbyScreen`), a banner (`AdBanner`) at the bottom of the lobby only, and one interstitial when a Draw Together or Art Battle match finishes (`DtResultScreen`, `BattleResultScreen`). Rewarded ads stay user-initiated on the Premium screen.
- Do not show the app-open ad again when the app resumes. Do not show an interstitial when leaving Trace Art or when returning to the lobby. Do not put `CollapsiblePageAd` or a native ad on every page. Native ads opened an AdMob validator popup.
- Live IDs are Android units. iPhone uses Google test units until iOS units are pasted into `_iosLive*` in `app_config.dart` (and the iOS AdMob app ID into `ios/Runner/Info.plist` `GADApplicationIdentifier`).
- Put your own phones in `AppConfig.adTestDeviceIds` while testing. The AdMob error is printed as `[Ads] ...` and shown small at the bottom of Settings.

## Real matches (Firebase, updated 2026-10-27)
- Public Art Battle (2 and 4 players) and Draw Together Quick Match / Random Match wait for real people only (`fillBots: false`). Do not put a computer in an empty seat.
- Every open app writes `matchmaking/online/<uid>` (idle while the person is on any page). A public search invites those phones into the room, so the other player does not have to be on the search screen. Draw Together public searches share queue `dt_public`. Art Battle 2-player uses `p2` and 4-player uses `p4`, so several pairs can match one after another.
- If nobody joins within `BattleService.publicSearchMs` (60 seconds), close the search screen, go back, and show `noPlayerFound` ("No player found"). That string is in all 8 languages. The search overlay has its own back button.
- Invite Friend: the host gets a 4-digit code and waits on queue `dt_code_<code>` (`privateRoomMs` is 2 minutes, then the lobby retries). The friend uses Join Room with that code. Both phones sign in anonymously and meet on Realtime Database `https://artmate-photo-sketch-default-rtdb.firebaseio.com` (United States). Rules require `auth != null` on `matchmaking` and `rooms`. Anonymous sign-in is enabled.
- Draw alone (`solo: true`) is the only mode that still plays against the computer. Art Battle 2-player, Art Battle 4-player, and Draw Together online never put a computer in a seat. If nobody is online, the search ends after `publicSearchMs` and shows `noPlayerFound`.
- Live chat is already real-time on Firebase, path `rooms/<roomId>/chat`. Draw Together uses it during the drawing. Art Battle 2-player and 4-player uses the same path (`lib/screens/battle/battle_chat.dart`). Do not add a second database. Messages are filtered by `cleanChat`.
- `android/app/google-services.json` is not in this zip (it holds the API key). Keep the existing file. Do not create a new Firebase project.
- Crashlytics is integrated (`firebase_crashlytics`, Gradle plugin `com.google.firebase.crashlytics` 3.0.8). `lib/main.dart` sends Flutter and async crashes. A report uploads the next time the app opens. Do not add a second crash reporter.
- Phones sign in anonymously for matches. There is no Google or email sign-in screen. Onboarding (name, avatar, age) is stored on the phone only.

## First launch (updated 2026-10-27)
- Splash → Language → Intro 1–3 → Name → Avatar (photo or 24 emoji) → Age → Purpose → Interests → streak gift → Lobby → "You got a new frame!".
- A phone that already finished onboarding skips this. Uninstall or clear data to see it again.

## Play signing
- Release builds use `android/key.properties` when that file exists. It is not in this zip. The upload key lives outside the project and must be reused for every Play update. Do not create a new keystore.
- `billingTestMode` is still true. The Play sheet is real Google Play Billing (`premium_yearly`, `premium_weekly`); if Play cannot open, a local test sheet grants Premium without charging. Do not ship `billingTestMode = true` to real users.
- Phone APKs must include `armeabi-v7a` as well as `arm64-v8a`. The Galaxy A13 is 32-bit and crashes on an arm64-only APK (`libflutter.so` not found). Build with `flutter build apk --release --target-platform android-arm,android-arm64`.

## Main tabs (updated 2026-12-04, build 2026-12-04a)
- `LobbyScreen` is now a shell with a bottom bar: Home / Friends / Learn / Challenges (`LobbyScreen.tab` ValueNotifier switches tabs). It still starts music, asks for notifications, shows the frame gift and the one app-open ad. `AdBanner` sits above the bottom bar (same single banner placement).
- Home = `DrawTogetherScreen(home: true)`: top bar (avatar → Profile, Global → `GlobalLobbyScreen`, streak, crown → Premium), category chips, "Lesson of the day" card (Popular only; `lib/core/daily.dart`, +100 coins once a day), picture grid with a dashed "Request content" tile (`RequestLessonScreen`) and Random Match / Join Room buttons that shrink while scrolling.
- Friends (`lib/screens/tabs/friend_tab.dart`): Friends / Messages / History, search, add by 6-letter friend code (`matchmaking/codes/<code>`), Create Room (DtLobbyScreen), invite a buddy (DtLobbyScreen with `inviteUid`).
- Learn (`tabs/learn_tab.dart`): step-by-step demo, "Ready to draw?" → Trace Art, plus Trace Art and Art Battle banners.
- Challenges (`tabs/challenge_tab.dart`): coins, reset countdown, Today and Big goals. Counters live in `AppState` (todayDrawings, todayFriendDraws, todayFriendsAdded, todayShares, totals, `claimed`).
- Global Lobby: online people from `matchmaking/online` (presence now also writes `hidden`), chat at `rooms/global_lobby/chat` (filtered by `cleanChat`, hidden when chat is off in Settings), "Others can see me" toggle, tap a person → Invite to draw / Profile / Add friend / Chat.
- Friend invites write `matchmaking/online/<uid>/invite` with `type: 'friend'` and a room code; `OnlinePlayers` shows an Accept dialog and joins with `DtGameScreen(joinCode:)`.
- Content requests are written to `rooms/_requests/chat` (inside the existing rules).

## Update 2026-12-07 (build 2026-12-07a)
- Floating tab bar: `_BottomNav` in `lobby_screen.dart` floats over the tabs (rounded, shadow). Tabs keep `LobbyScreen.navSpace` free at the bottom. The single `AdBanner` sits under it.
- Real people only: the "I'll draw by myself" (computer buddy) button was removed from `DtLobbyScreen`. Random Match first opens `PickDrawingScreen` (3 pictures, "For you", Shuffle) and then searches `dt_public`.
- Draw Together extras (live on Firebase, `rooms/<roomId>/events`): 🎁 gifts (Gift / Effect / Frame, paid with coins, `lib/dt/gifts.dart`, sheet `dt_gift_sheet.dart`). Both phones play the animation. A frame gift is added to the receiver's `frames` and can be worn (`RingFramePainter` in `FramedAvatar`). Tap the partner's tile → Mute chat / Add friend (sends a friend request event). "Skip" shows when a step has no ink after 20 s.
- Learn tab: after the "Ready to draw?" intro (`learnIntroSeen`) it shows topics (`lib/core/learn_path.dart`) → `TopicPathScreen` (lesson card + "My drawing path" with levels, lessons open one by one using `AppState.traced`) and `MyProgressScreen` (My drawings, Colours wheel, My map, Stickers).
- New big goals: friend streak 7 days (`liveFriendStreak`), gifts to 100 players (`giftedPlayers`), bring a new friend (`codeFriends`).

## Conventions
- State: `AppScope.of(context)` / `AppScope.read(context)`; no external state library.
- Every UI string goes through `tr()` and must be added to **all 8** language maps in `lib/core/strings.dart`.
- Drawings are vector paths in 0..1 units; strokes are `BStroke` (`lib/battle/battle_data.dart`).
- Before publishing: `AppConfig.billingTestMode = false`, real privacy/terms URLs, release signing key.
