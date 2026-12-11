import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:multiads/multiads.dart';

import '../controllers/recording_status_controller.dart';

/// Single entry point for every ad in the app: App Open, Interstitial and
/// Rewarded. Built on the local `multiads` package and driven by the remote
/// ads configuration.
///
/// Rules that keep ads from ever hurting the core app:
///  * Nothing is awaited before `runApp`; startup is never delayed.
///  * Every network/SDK step has a timeout and every failure is swallowed.
///  * Fail-open: [interstitial] and [rewarded] only show an ad that is
///    ALREADY loaded. They never wait for a load, so when no ad is ready (not
///    loaded, no fill, disabled remotely, SDK failed) they return instantly and
///    the caller simply continues. A skipped/closed rewarded ad still lets the
///    action continue; the action is never gated on earning the reward.
///  * One ad at a time, so ads can never overlap or fire twice for one tap.
///    There is no waiting period between ads.
///  * All ad unit IDs come only from the remote config; none exist in code.
///  * No ad is shown while a recording is active (it would be captured into
///    the clip) or while the app is not in the foreground.
///  * Remote config is respected: an ad type is only used if the config lists
///    a real network (`admob` / `applovin` / `facebook` / `ironsource`) for it.
class AdService {
  AdService._();
  static final AdService instance = AdService._();

  /// Remote ads configuration (same file the multiads package expects).
  static const String _configUrl =
      'https://drive.google.com/uc?export=download&id=1PusT79fI_cMUjF7dODxrSwC132E_3e8z';

  static const Duration _configTimeout = Duration(seconds: 5);
  static const Duration _sdkInitTimeout = Duration(seconds: 8);
  static const Duration _presentTimeout = Duration(seconds: 60);

  /// Don't trigger a manual interstitial reload until the initial preload has
  /// had this long, and never more often than [_reloadThrottle].
  static const Duration _reloadGrace = Duration(seconds: 20);
  static const Duration _reloadThrottle = Duration(seconds: 30);

  MultiAds? _ads;
  Future<void>? _startFuture;
  bool _launchAttempted = false;

  int _interNetworks = 0;
  int _rewardNetworks = 0;
  bool _appOpenEnabled = false;

  bool _presenting = false;
  DateTime? _preloadStartedAt;
  DateTime? _lastInterReload;

  bool get _interEnabled => _interNetworks > 0;
  bool get _rewardEnabled => _rewardNetworks > 0;

  // ─── Startup ─────────────────────────────────────────────────────────────

  /// Starts loading in the background. Safe to call more than once. Never throws.
  Future<void> start() => _startFuture ??= _start();

  Future<void> _start() async {
    try {
      final response = await http
          .get(Uri.parse(_configUrl))
          .timeout(_configTimeout);
      if (response.statusCode != 200) {
        _log('config HTTP ${response.statusCode} — ads off');
        return;
      }

      // Every ad unit ID and network choice comes ONLY from this remote file.
      // No ad unit ID exists anywhere in the app code.
      final body = sanitizeConfig(response.body);
      _readConfigFlags(body);

      // Nothing to show → don't start any SDK.
      if (!_appOpenEnabled && !_interEnabled && !_rewardEnabled) {
        _log('config has no enabled ads — nothing to start');
        return;
      }

      final ads = MultiAds(
        body,
        config: MultiAdsConfig(
          admobTestDeviceIds: const ['79738754EC81FA5F64972928128B2FFF'],
          facebookTestingId: 'd1a0df1f-2528-4e41-a4d3-1b401ba14f7d',
          // Facebook/Meta tracking stays off.
          facebookiOSTrackingEnabled: false,
          enableLogs: kDebugMode,
        ),
      );

      await ads.init().timeout(_sdkInitTimeout);

      // App Open first, so a cold-start launch ad is never delayed.
      await ads.openAdsInstance.loadAppOpenAd();

      _ads = ads;

      // Interstitial + rewarded preload in the background, after App Open.
      unawaited(_preloadFullScreenAds(ads));
    } catch (e) {
      _log('ads unavailable ($e)');
    }
  }

  Future<void> _preloadFullScreenAds(MultiAds ads) async {
    _preloadStartedAt = DateTime.now();
    try {
      for (var i = 0; i < _interNetworks; i++) {
        await ads.interInstance.loadInterstitialAd();
      }
    } catch (e) {
      _log('interstitial preload failed ($e)');
    }
    try {
      for (var i = 0; i < _rewardNetworks; i++) {
        await ads.rewardInstance.loadRewardAd();
      }
    } catch (e) {
      _log('rewarded preload failed ($e)');
    }
  }

  /// Networks that must never run in this app, whatever the remote config says.
  ///
  /// Facebook Audience Network declares tracking (`NSPrivacyTracking` plus
  /// tracking domains) in its privacy manifest. This app has no App Tracking
  /// Transparency prompt, so tracking is not authorized and the network is
  /// removed from every placement before the config reaches the ads package.
  static const Set<String> _blockedNetworks = <String>{Networks.facebook};

  /// Removes [_blockedNetworks] from the remote config's placement lists.
  /// Never throws: on any parse problem the original text is returned (the
  /// blocked network then still can't be counted as enabled, see
  /// [_countNetworks]).
  @visibleForTesting
  String sanitizeConfig(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return raw;
      final root = decoded['ads'] is Map<String, dynamic>
          ? decoded['ads'] as Map<String, dynamic>
          : decoded;
      final settings = root['settings'];
      if (settings is! Map) return raw;

      var removed = false;
      for (final key in const ['banners', 'inters', 'natives', 'rewards']) {
        final value = settings[key];
        if (value is! List) continue;
        final kept = value
            .where((e) => !_blockedNetworks.contains(e.toString()))
            .toList();
        if (kept.length != value.length) removed = true;
        settings[key] = kept;
      }
      if (_blockedNetworks.contains(settings['openads']?.toString())) {
        settings['openads'] = 'false';
        removed = true;
      }
      if (removed) _log('blocked network removed from remote config');
      return jsonEncode(decoded);
    } catch (_) {
      return raw;
    }
  }

  /// Reads which ad types the remote config enables. A type is enabled only
  /// when its list names a real network; values like "false" mean disabled.
  void _readConfigFlags(String raw) {
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final root = decoded['ads'] is Map<String, dynamic>
          ? decoded['ads'] as Map<String, dynamic>
          : decoded;
      final settings = root['settings'];
      if (settings is! Map) return;
      _interNetworks = _countNetworks(settings['inters']);
      _rewardNetworks = _countNetworks(settings['rewards']);
      _appOpenEnabled = _countNetworks(settings['openads']) > 0;
      _log(
        'remote config: appOpen=$_appOpenEnabled '
        'interstitial=$_interNetworks rewarded=$_rewardNetworks',
      );
    } catch (_) {
      _interNetworks = 0;
      _rewardNetworks = 0;
      _appOpenEnabled = false;
    }
  }

  static int _countNetworks(dynamic value) {
    const known = <String>{
      Networks.admob,
      Networks.applovin,
      Networks.ironsource,
    };
    final items = value is List
        ? value
        : (value is String ? <dynamic>[value] : const <dynamic>[]);
    return items.where((e) => known.contains(e.toString())).length;
  }

  // ─── App Open (cold start) ───────────────────────────────────────────────

  /// Shows the App Open ad if one is ready within [maxWait]; otherwise returns
  /// immediately so the app continues as normal. Only acts once per launch.
  Future<void> showOnLaunch({
    Duration maxWait = const Duration(seconds: 4),
  }) async {
    if (_launchAttempted) return;
    _launchAttempted = true;

    try {
      final startFuture = _startFuture;
      if (startFuture == null) return;

      // One overall deadline: wait for the background load, then keep polling
      // for the ad itself until the same deadline.
      final deadline = DateTime.now().add(maxWait);
      await startFuture.timeout(maxWait, onTimeout: () {});

      final ads = _ads;
      if (ads == null) {
        _log('ads not ready before deadline');
        return;
      }

      while (!ads.isAppOpenAdReady && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (!ads.isAppOpenAdReady) {
        _log('no App Open ad loaded (no fill)');
        return;
      }

      final dismissed = Completer<void>();
      AdCallbacks.onAppOpenDismissed = () {
        if (!dismissed.isCompleted) dismissed.complete();
      };

      _presenting = true;
      final presented = ads.showAppOpenAdIfAvailable();
      if (!presented) {
        AdCallbacks.onAppOpenDismissed = null;
        return;
      }

      await dismissed.future.timeout(_presentTimeout, onTimeout: () {});
    } catch (e) {
      AdCallbacks.onAppOpenDismissed = null;
      _log('App Open show failed ($e)');
    } finally {
      _presenting = false;
    }
  }

  // ─── Interstitial ────────────────────────────────────────────────────────

  /// Shows an interstitial if one is loaded and it is safe to do so. Resolves
  /// when the ad is closed, or immediately when no ad is shown. Never throws.
  Future<void> interstitial(String placement) async {
    final ads = _ads;
    if (ads == null || !_interEnabled || !_canPresent()) return;

    _presenting = true;
    try {
      // The package rotates networks on every `interInstance` access. If the
      // network picked has nothing loaded it calls back synchronously, so try
      // the next one before giving up.
      var shown = false;
      for (var i = 0; i < _interNetworks && !shown; i++) {
        final done = Completer<void>();
        AdCallbacks.onInterstitialDismissed = () {
          if (!done.isCompleted) done.complete();
        };

        ads.interInstance.showInterstitialAd();

        // Callback not fired yet → an ad is on screen.
        if (!done.isCompleted) {
          shown = true;
          _log('interstitial shown ($placement)');
          await done.future.timeout(_presentTimeout, onTimeout: () {});
        }
      }
      AdCallbacks.onInterstitialDismissed = null;
      if (!shown) _reloadInterstitialIfStale(ads);
    } catch (e) {
      AdCallbacks.onInterstitialDismissed = null;
      _log('interstitial failed ($placement): $e');
    } finally {
      _presenting = false;
    }
  }

  void _reloadInterstitialIfStale(MultiAds ads) {
    final started = _preloadStartedAt;
    if (started == null) return;
    final now = DateTime.now();
    if (now.difference(started) < _reloadGrace) return;
    final last = _lastInterReload;
    if (last != null && now.difference(last) < _reloadThrottle) return;
    _lastInterReload = now;
    try {
      unawaited(
        ads.interInstance.loadInterstitialAd().catchError((Object _) {}),
      );
    } catch (_) {}
  }

  // ─── Rewarded ────────────────────────────────────────────────────────────

  /// Shows a rewarded ad if one is loaded and it is safe to do so. Resolves
  /// when the ad is closed, or immediately when no ad is shown. The caller
  /// proceeds either way: a skipped or failed ad never blocks the action.
  Future<void> rewarded(String placement) async {
    final ads = _ads;
    if (ads == null || !_rewardEnabled || !_canPresent()) return;

    _presenting = true;
    try {
      // Same network fallback as interstitials: the callback fires
      // synchronously when the chosen network has nothing to show (and it
      // starts a reload), so try the next network.
      for (var i = 0; i < _rewardNetworks; i++) {
        final done = Completer<void>();
        ads.rewardInstance.showRewardAd(() {
          if (!done.isCompleted) done.complete();
        });

        if (!done.isCompleted) {
          _log('rewarded shown ($placement)');
          await done.future.timeout(_presentTimeout, onTimeout: () {});
          break;
        }
      }
    } catch (e) {
      _log('rewarded failed ($placement): $e');
    } finally {
      _presenting = false;
    }
  }

  // ─── Guards ──────────────────────────────────────────────────────────────

  bool _canPresent() {
    // One ad at a time: prevents overlap and duplicate triggers.
    if (_presenting) return false;

    // Never cover or get captured into an active recording.
    if (recordingStatusController.isActive) return false;

    // Only present while the app is in the foreground.
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
      return false;
    }

    // No cooldown: an ad may follow another immediately. Only simultaneous
    // ads are prevented (the `_presenting` check above).
    return true;
  }

  void _log(String message) {
    if (kDebugMode) debugPrint('AdService: $message');
  }
}
