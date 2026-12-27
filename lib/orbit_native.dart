import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class PickedAudioFile {
  const PickedAudioFile({required this.uri, required this.name});

  final String uri;
  final String name;
}

class ShakeSample {
  const ShakeSample(this.id, this.dx, this.dy);

  final int id;
  final double dx;
  final double dy;
}

/// Global shake signal incremented whenever the physical phone is shaken
/// (or simulated via [OrbitNative.triggerShake]).
final ValueNotifier<int> orbitShakeSignal = ValueNotifier<int>(0);

/// Directional linear-acceleration vector from the phone's accelerometer so
/// toys are tossed around realistically while shaking and settle smoothly when
/// the phone stops moving.
final ValueNotifier<ShakeSample> orbitShakeVector = ValueNotifier<ShakeSample>(
  const ShakeSample(0, 0, 0),
);

class OrbitNative {
  static const _channel = MethodChannel('id.rusdi.orbit_alarm/native');
  static const _shakeChannel = EventChannel('id.rusdi.orbit_alarm/shake');
  static StreamSubscription<dynamic>? _shakeSub;

  static void startShakeListening() {
    if (kIsWeb || _shakeSub != null) return;
    try {
      _shakeSub = _shakeChannel.receiveBroadcastStream().listen((event) {
        if (event is Map) {
          final ax = (event['ax'] as num?)?.toDouble() ?? 0.0;
          final ay = (event['ay'] as num?)?.toDouble() ?? 0.0;
          final nextId = orbitShakeSignal.value + 1;
          // Negate ax so tilting/shaking right throws toys naturally right/left
          // with inertia, and map vertical accel to screen Y.
          orbitShakeVector.value = ShakeSample(nextId, -ax, ay);
          orbitShakeSignal.value = nextId;
        } else {
          triggerShake();
        }
      }, onError: (_) {});
    } catch (_) {
      // Non-Android / widget tests do not register the EventChannel.
    }
  }

  static void stopShakeListening() {
    _shakeSub?.cancel();
    _shakeSub = null;
  }

  static void triggerShake([double dx = 12, double dy = -14]) {
    final nextId = orbitShakeSignal.value + 1;
    orbitShakeVector.value = ShakeSample(nextId, dx, dy);
    orbitShakeSignal.value = nextId;
  }

  static Future<PickedAudioFile?> pickAudioFile() async {
    if (kIsWeb) return null;
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'pickAudioFile',
      );
      final uri = result?['uri'] as String?;
      final name = result?['name'] as String?;
      if (uri == null || uri.isEmpty) return null;
      return PickedAudioFile(
        uri: uri,
        name: (name == null || name.isEmpty) ? 'Audio' : name,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> previewSound(String source) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('previewSound', {'source': source});
    } catch (_) {}
  }

  static Future<void> playAlarm(String source) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('playAlarm', {'source': source});
    } catch (_) {}
  }

  static Future<void> stopSound() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('stopSound');
    } catch (_) {}
  }

  static Future<bool> openUrl(String url) async {
    if (kIsWeb) return false;
    try {
      final opened = await _channel.invokeMethod<bool>('openUrl', {'url': url});
      return opened ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setLockscreenFlags(bool enabled) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('setLockscreenFlags', {
        'enabled': enabled,
      });
    } catch (_) {}
  }

  static Future<void> requestStartupPermissions() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('requestStartupPermissions');
    } catch (_) {}
  }
}
