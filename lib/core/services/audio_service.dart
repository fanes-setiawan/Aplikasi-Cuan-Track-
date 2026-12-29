import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum CuanSoundCue {
  splashSuccess,
  income,
  expense,
  success,
  error,
  click,
  notification,
}

typedef SoundPlayHandler =
    Future<void> Function(CuanSoundCue cue, String assetPath, double volume);

/// Singleton audio feedback service for Cuan Track.
///
/// Uses a cohesive acoustic palette:
/// - [playSplashSuccess]: gentle "Ting-Tung!" chime played strictly once per startup
/// - [playIncome]: warm rising positive chime
/// - [playExpense]: soft, calm transaction settle sound
///
/// Respects device silent mode (`AVAudioSessionCategory.ambient` on iOS,
/// `AndroidAudioFocus.none` + `assistanceSonification` on Android) so background
/// music is never interrupted, and lives at app scope so navigation never cuts
/// off playback.
class AudioService {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;
  AudioService._internal();

  static const Map<CuanSoundCue, String> cueAssets = <CuanSoundCue, String>{
    CuanSoundCue.splashSuccess: 'sounds/splash_chime.wav',
    CuanSoundCue.income: 'sounds/income_chime.wav',
    CuanSoundCue.expense: 'sounds/expense_soft.wav',
    CuanSoundCue.success: 'sounds/success.mp3',
    CuanSoundCue.error: 'sounds/error.mp3',
    CuanSoundCue.click: 'sounds/click.wav',
    CuanSoundCue.notification: 'sounds/notification.wav',
  };

  static const Map<CuanSoundCue, double> cueVolumes = <CuanSoundCue, double>{
    CuanSoundCue.splashSuccess: 0.48,
    CuanSoundCue.income: 0.62,
    CuanSoundCue.expense: 0.56,
    CuanSoundCue.success: 0.62,
    CuanSoundCue.error: 0.62,
    CuanSoundCue.click: 0.35,
    CuanSoundCue.notification: 0.50,
  };

  static const Duration _debounceInterval = Duration(milliseconds: 220);

  final Map<CuanSoundCue, AudioPlayer> _players = <CuanSoundCue, AudioPlayer>{};
  final Map<CuanSoundCue, DateTime> _lastPlayedAt = <CuanSoundCue, DateTime>{};

  bool _isInitialized = false;
  bool _soundEnabled = true;
  bool _splashChimePlayedThisSession = false;

  /// Optional test hook allowing deterministic sound verification without
  /// platform audio codecs.
  @visibleForTesting
  SoundPlayHandler? playHandlerOverride;

  bool get soundEnabled => _soundEnabled;
  bool get hasPlayedSplashChimeThisSession => _splashChimePlayedThisSession;

  void setSoundEnabled(bool enabled) {
    _soundEnabled = enabled;
  }

  Future<void> init() async {
    if (_isInitialized) return;
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: false,
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.assistanceSonification,
            audioFocus: AndroidAudioFocus.none,
          ),
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.ambient,
            options: const {AVAudioSessionOptions.mixWithOthers},
          ),
        ),
      );

      for (final cue in CuanSoundCue.values) {
        final player = _getOrCreatePlayer(cue);
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setVolume(cueVolumes[cue] ?? 0.55);
      }

      _isInitialized = true;
    } catch (e) {
      debugPrint('Audio init error: $e');
    }
  }

  AudioPlayer _getOrCreatePlayer(CuanSoundCue cue) {
    return _players.putIfAbsent(cue, () => AudioPlayer());
  }

  Future<bool> _playCue(
    CuanSoundCue cue, {
    bool triggerLightHaptic = false,
    bool triggerMediumHaptic = false,
    bool triggerHeavyHaptic = false,
  }) async {
    if (!_soundEnabled) return false;

    final now = DateTime.now();
    final last = _lastPlayedAt[cue];
    if (last != null && now.difference(last) < _debounceInterval) {
      return false;
    }
    _lastPlayedAt[cue] = now;

    final assetPath = cueAssets[cue]!;
    final volume = cueVolumes[cue] ?? 0.55;

    if (playHandlerOverride != null) {
      await playHandlerOverride!(cue, assetPath, volume);
      return true;
    }

    try {
      if (triggerHeavyHaptic) {
        await HapticFeedback.heavyImpact();
      } else if (triggerMediumHaptic) {
        await HapticFeedback.mediumImpact();
      } else if (triggerLightHaptic) {
        await HapticFeedback.lightImpact();
      }

      final player = _getOrCreatePlayer(cue);
      if (player.state == PlayerState.playing) {
        await player.stop();
      }
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(volume);
      await player.play(AssetSource(assetPath));
      return true;
    } catch (e) {
      debugPrint('AudioService._playCue($cue) error: $e');
      return false;
    }
  }

  /// Plays the signature gentle "Ting-Tung!" chime strictly ONCE per app cold
  /// start when Splash initialization succeeds and transitions onward.
  Future<bool> playSplashSuccess() async {
    if (_splashChimePlayedThisSession) return false;
    _splashChimePlayedThisSession = true;
    return _playCue(CuanSoundCue.splashSuccess);
  }

  /// Warm rising positive chime for income transactions.
  Future<bool> playIncome() {
    return _playCue(CuanSoundCue.income, triggerMediumHaptic: true);
  }

  /// Soft, calm transaction settle sound for expense transactions.
  Future<bool> playExpense() {
    return _playCue(CuanSoundCue.expense, triggerLightHaptic: true);
  }

  Future<bool> playSuccess() {
    return _playCue(CuanSoundCue.success, triggerMediumHaptic: true);
  }

  Future<bool> playError() {
    return _playCue(CuanSoundCue.error, triggerHeavyHaptic: true);
  }

  Future<bool> playClick() {
    return _playCue(CuanSoundCue.click, triggerLightHaptic: true);
  }

  Future<bool> playNotification() {
    return _playCue(CuanSoundCue.notification, triggerMediumHaptic: true);
  }

  /// Cleanly releases underlying audio players (safe to call multiple times).
  Future<void> dispose() async {
    final activePlayers = List<AudioPlayer>.from(_players.values);
    _players.clear();
    _isInitialized = false;
    for (final player in activePlayers) {
      try {
        await player.stop();
        await player.dispose();
      } catch (_) {}
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _splashChimePlayedThisSession = false;
    _lastPlayedAt.clear();
    _soundEnabled = true;
    playHandlerOverride = null;
  }
}
