import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../core/app_config.dart';
import '../core/strings.dart';

/// AdMob placements from the Photo Sketch sheet.
/// Premium players see no ads. Rewarded ads only play when the user taps.
class Ads {
  Ads._();

  static bool Function() isPremium = () => false;

  static InterstitialAd? _interstitial;
  static RewardedAd? _rewarded;
  static AppOpenAd? _appOpen;
  static bool _showing = false;
  static DateTime _lastFullScreen = DateTime.fromMillisecondsSinceEpoch(0);

  static bool get allowed => !isPremium();

  /// Height of the bottom ad, so screens leave room for it.
  static final ValueNotifier<double> pageAdHeight = ValueNotifier(0);

  /// Latest ad problem in plain words (shown small at the bottom of
  /// Settings so you can see why ads don't fill), or null when ads work.
  static final ValueNotifier<String?> lastError = ValueNotifier(null);

  /// Turns an AdMob load error into a short explanation.
  static void report(String placement, LoadAdError error) {
    final why = switch (error.code) {
      0 => 'internal error',
      1 => 'invalid request: check the ad unit ID and app ID',
      2 => 'network error',
      3 => 'no fill: AdMob has no ad yet (new app/units, app not '
          'approved, or no app-ads.txt). Normal for a new app',
      8 => 'app ID missing or wrong in AndroidManifest / Info.plist',
      9 => 'no fill for this mediation network',
      _ => error.message,
    };
    final text = '$placement ad: code ${error.code}, $why';
    debugPrint('[Ads] $text | ${error.message}');
    lastError.value = text;
  }

  static void _ok() => lastError.value = null;

  /// Opens the Premium page (set in main.dart). Used by the in-house
  /// "Go Premium" card that fills the ad space while AdMob has no ad.
  static VoidCallback? onHouseAdTap;

  static Future<void> init() async {
    try {
      await MobileAds.instance.initialize();
      if (AppConfig.adTestDeviceIds.isNotEmpty) {
        await MobileAds.instance.updateRequestConfiguration(
            RequestConfiguration(testDeviceIds: AppConfig.adTestDeviceIds));
      }
    } catch (e) {
      debugPrint('Ads init failed: $e');
      lastError.value = 'Ads SDK did not start: $e';
      return;
    }
    _loadInterstitial();
    _loadRewarded();
    _loadAppOpen();
  }

  static void showAppOpen() {
    if (!allowed || _showing) return;
    if (DateTime.now().difference(_lastFullScreen) <
        const Duration(seconds: 30)) {
      return;
    }
    final ad = _appOpen;
    if (ad == null) {
      _loadAppOpen();
      return;
    }
    _appOpen = null;
    _showing = true;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        _showing = false;
        _lastFullScreen = DateTime.now();
        ad.dispose();
        _loadAppOpen();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        _showing = false;
        ad.dispose();
        _loadAppOpen();
      },
    );
    ad.show();
  }

  /// Full-screen ad after a finished Draw Together or Art Battle match.
  static void showInterstitial() {
    if (!allowed || _showing) return;
    final ad = _interstitial;
    if (ad == null) {
      _loadInterstitial();
      return;
    }
    _interstitial = null;
    _showing = true;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        _showing = false;
        _lastFullScreen = DateTime.now();
        ad.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        _showing = false;
        ad.dispose();
        _loadInterstitial();
      },
    );
    ad.show();
  }

  /// User tapped "Watch ad" (rewarded must be opt-in).
  static void showRewarded() {
    if (!allowed || _showing) return;
    final ad = _rewarded;
    if (ad == null) {
      _loadRewarded();
      return;
    }
    _rewarded = null;
    _showing = true;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        _showing = false;
        _lastFullScreen = DateTime.now();
        ad.dispose();
        _loadRewarded();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        _showing = false;
        ad.dispose();
        _loadRewarded();
      },
    );
    ad.show(onUserEarnedReward: (_, __) {});
  }

  static void _loadInterstitial() {
    InterstitialAd.load(
      adUnitId: AppConfig.interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitial = ad;
          _ok();
        },
        onAdFailedToLoad: (error) => report('Interstitial', error),
      ),
    );
  }

  static void _loadRewarded() {
    RewardedAd.load(
      adUnitId: AppConfig.rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewarded = ad;
          _ok();
        },
        onAdFailedToLoad: (error) => report('Rewarded', error),
      ),
    );
  }

  static void _loadAppOpen() {
    AppOpenAd.load(
      adUnitId: AppConfig.appOpenAdUnitId,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          _appOpen = ad;
          _ok();
        },
        onAdFailedToLoad: (error) => report('App open', error),
      ),
    );
  }
}

class AdBanner extends StatefulWidget {
  const AdBanner({super.key});

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    if (!Ads.allowed) return;
    final ad = BannerAd(
      size: AdSize.banner,
      adUnitId: AppConfig.bannerAdUnitId,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          Ads.report('Banner', error);
        },
      ),
    );
    _ad = ad;
    ad.load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();
    return SizedBox(
      width: ad.size.width.toDouble(),
      height: ad.size.height.toDouble(),
      child: AdWidget(ad: ad),
    );
  }
}

class AdNative extends StatefulWidget {
  const AdNative({super.key});

  @override
  State<AdNative> createState() => _AdNativeState();
}

class _AdNativeState extends State<AdNative> {
  NativeAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    if (!Ads.allowed) return;
    final ad = NativeAd(
      adUnitId: AppConfig.nativeAdUnitId,
      request: const AdRequest(),
      nativeTemplateStyle: NativeTemplateStyle(
        templateType: TemplateType.small,
      ),
      listener: NativeAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          Ads.report('Native', error);
        },
      ),
    );
    _ad = ad;
    ad.load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();
    return SizedBox(height: 120, child: AdWidget(ad: ad));
  }
}

/// Tracks the visible route so the bottom ad can reload on every page.
class AdRoutes extends NavigatorObserver {
  static final ValueNotifier<String> page = ValueNotifier('/');

  void _set(Route<dynamic>? route) {
    page.value = route?.settings.name ?? '/';
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _set(newRoute);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(previousRoute);
}

/// Bottom ad used on every screen after the splash, matching the reference
/// app: "Ad Loading..." until the ad arrives, then a medium native ad with a
/// chevron that closes it on this page.
///
/// So the ad space is never empty and never disappears:
/// 1. it asks for the NATIVE ad (the big one);
/// 2. if AdMob has none, it asks for a BANNER ad (fills more often);
/// 3. if both fail, our own "Go Premium" card fills the space, and the
///    real ads are asked for again in the background (10 s, 20 s, 40 s,
///    then every 60 s) — the moment one arrives it replaces the card.
class CollapsiblePageAd extends StatefulWidget {
  const CollapsiblePageAd({super.key});

  static const double loadingHeight = 36;
  static const double loadedHeight = 300;

  @override
  State<CollapsiblePageAd> createState() => _CollapsiblePageAdState();
}

class _CollapsiblePageAdState extends State<CollapsiblePageAd> {
  NativeAd? _native;
  BannerAd? _banner;
  bool _closed = false;
  bool _house = false; // showing our own Premium card
  int _round = 0;
  Timer? _retry;

  /// Pauses before the next native+banner round (the last one repeats).
  static const List<Duration> _retryAfter = [
    Duration(seconds: 10),
    Duration(seconds: 20),
    Duration(seconds: 40),
    Duration(seconds: 60),
  ];

  static const double houseHeight = 64;

  bool get _hasAd => _native != null || _banner != null;

  @override
  void initState() {
    super.initState();
    if (!Ads.allowed) {
      _publish(0);
      return;
    }
    _publish(CollapsiblePageAd.loadingHeight);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadNative());
  }

  void _publish(double height) {
    if (Ads.pageAdHeight.value != height) Ads.pageAdHeight.value = height;
  }

  bool get _stopped => !mounted || _closed;

  // ---------------------------------------------------------------- native
  void _loadNative() {
    if (_stopped) return;
    final ad = NativeAd(
      adUnitId: AppConfig.nativeAdUnitId,
      request: const AdRequest(),
      nativeTemplateStyle: NativeTemplateStyle(
        templateType: TemplateType.medium,
        mainBackgroundColor: Colors.white,
        cornerRadius: 10,
      ),
      listener: NativeAdListener(
        onAdLoaded: (ad) {
          if (_stopped) {
            ad.dispose();
            return;
          }
          Ads._ok();
          final oldBanner = _banner;
          setState(() {
            _native = ad as NativeAd;
            _banner = null;
            _house = false;
          });
          // Dispose the banner only after it has left the screen.
          WidgetsBinding.instance
              .addPostFrameCallback((_) => oldBanner?.dispose());
          _publish(CollapsiblePageAd.loadedHeight);
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          Ads.report('Page (native)', error);
          // Already showing a banner? Keep it, just try native later.
          if (_banner != null) {
            _scheduleRetry();
          } else {
            _loadBanner();
          }
        },
      ),
    );
    ad.load();
  }

  // ---------------------------------------------------------------- banner
  Future<void> _loadBanner() async {
    if (_stopped) return;
    AdSize size = AdSize.banner;
    try {
      final w = MediaQuery.of(context).size.width.truncate();
      final adaptive =
          await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(w);
      if (adaptive != null) size = adaptive;
    } catch (_) {}
    if (_stopped) return;
    final ad = BannerAd(
      size: size,
      adUnitId: AppConfig.bannerAdUnitId,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (_stopped) {
            ad.dispose();
            return;
          }
          Ads._ok();
          setState(() {
            _banner = ad as BannerAd;
            _house = false;
          });
          _publish(size.height.toDouble() + 4);
          // A banner is up; still try for the bigger native ad later.
          _scheduleRetry();
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          Ads.report('Page (banner)', error);
          _scheduleRetry();
        },
      ),
    );
    ad.load();
  }

  void _scheduleRetry() {
    if (_stopped) return;
    if (!_hasAd && !_house) {
      // No ad from AdMob yet: fill the space with our own card.
      setState(() => _house = true);
      _publish(houseHeight);
    }
    _retry?.cancel();
    final wait = _retryAfter[_round.clamp(0, _retryAfter.length - 1)];
    _round++;
    _retry = Timer(wait, _loadNative);
  }

  void _close() {
    _retry?.cancel();
    final n = _native, b = _banner;
    setState(() {
      _closed = true;
      _native = null;
      _banner = null;
    });
    _publish(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      n?.dispose();
      b?.dispose();
    });
  }

  @override
  void dispose() {
    _retry?.cancel();
    _native?.dispose();
    _banner?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!Ads.allowed || _closed) return const SizedBox.shrink();
    if (_house && !_hasAd) return const _HouseAd(height: houseHeight);
    // Material gives the text a proper style (this bar sits above the
    // pages, outside any Scaffold).
    if (!_hasAd) {
      return Material(
        color: const Color(0xFFE6E6E6),
        child: SizedBox(
          height: CollapsiblePageAd.loadingHeight,
          child: Center(
            child: Text(
              'Ad Loading...',
              style: const TextStyle(
                color: Color(0xFF8A8A8A),
                fontSize: 13,
                fontWeight: FontWeight.w500,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
      );
    }
    final banner = _banner;
    if (banner != null) {
      return Material(
        color: Colors.white,
        child: SizedBox(
          height: banner.size.height.toDouble() + 4,
          child: Center(
            child: SizedBox(
              width: banner.size.width.toDouble(),
              height: banner.size.height.toDouble(),
              child: AdWidget(ad: banner),
            ),
          ),
        ),
      );
    }
    return Material(
      color: Colors.white,
      child: SizedBox(
        height: CollapsiblePageAd.loadedHeight,
        child: Stack(
          children: [
            Positioned.fill(child: AdWidget(ad: _native!)),
            Positioned(
              top: 6,
              right: 8,
              child: Material(
                color: const Color(0xCC222222),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _close,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.keyboard_arrow_down,
                        color: Colors.white, size: 22),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Our own card in the ad space while AdMob has no ad: "Go Premium".
class _HouseAd extends StatelessWidget {
  const _HouseAd({required this.height});
  final double height;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: Ads.onHouseAdTap,
        child: SizedBox(
          height: height,
          child: Row(
            children: [
              const SizedBox(width: 14),
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1D6),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text('👑', style: TextStyle(fontSize: 24)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr(context, 'houseAdTitle'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF2A2A2A),
                            decoration: TextDecoration.none)),
                    const SizedBox(height: 2),
                    Text(tr(context, 'houseAdSub'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF7A7A7A),
                            decoration: TextDecoration.none)),
                  ],
                ),
              ),
              Container(
                margin: const EdgeInsets.only(right: 14, left: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [Color(0xFFFFB02E), Color(0xFFFF8A00)]),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(tr(context, 'houseAdBtn'),
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        decoration: TextDecoration.none)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
