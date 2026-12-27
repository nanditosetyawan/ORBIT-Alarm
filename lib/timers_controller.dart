import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'alarm_notifications.dart';
import 'orbit_native.dart';

/// Persistent stopwatch state shared across tab switches and app minimizes.
class OrbitStopwatchController extends ChangeNotifier {
  int _accumulatedMs = 0;
  int? _startedAtEpochMs;
  final List<Duration> _laps = [];
  Timer? _uiTimer;

  bool get running => _startedAtEpochMs != null;
  List<Duration> get laps => List.unmodifiable(_laps);

  Duration get elapsed {
    final started = _startedAtEpochMs;
    if (started == null) return Duration(milliseconds: _accumulatedMs);
    final diff = DateTime.now().millisecondsSinceEpoch - started;
    return Duration(milliseconds: _accumulatedMs + (diff > 0 ? diff : 0));
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _accumulatedMs = prefs.getInt('sw_accumulated_ms') ?? 0;
      _startedAtEpochMs = prefs.getInt('sw_started_at_ms');
      final rawLaps = prefs.getString('sw_laps_ms');
      if (rawLaps != null) {
        final decoded = (jsonDecode(rawLaps) as List).cast<num>();
        _laps
          ..clear()
          ..addAll(decoded.map((ms) => Duration(milliseconds: ms.toInt())));
      }
      if (running) _ensureUiTimer();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('sw_accumulated_ms', _accumulatedMs);
      if (_startedAtEpochMs != null) {
        await prefs.setInt('sw_started_at_ms', _startedAtEpochMs!);
      } else {
        await prefs.remove('sw_started_at_ms');
      }
      await prefs.setString(
        'sw_laps_ms',
        jsonEncode(_laps.map((d) => d.inMilliseconds).toList()),
      );
    } catch (_) {}
  }

  void _ensureUiTimer() {
    _uiTimer?.cancel();
    _uiTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (running) notifyListeners();
    });
  }

  void toggle({AlarmNotifications? notifications, bool isId = true}) {
    if (running) {
      _accumulatedMs = elapsed.inMilliseconds;
      _startedAtEpochMs = null;
      _uiTimer?.cancel();
      _uiTimer = null;
    } else {
      _startedAtEpochMs = DateTime.now().millisecondsSinceEpoch;
      _ensureUiTimer();
      notifications?.showStopwatchNotification(
        title: 'ORBIT Stopwatch',
        body: isId ? 'Stopwatch berjalan' : 'Stopwatch running',
      );
    }
    _persist();
    notifyListeners();
  }

  void addLap({
    AlarmNotifications? notifications,
    bool isId = true,
    required String formattedTime,
  }) {
    if (!running) return;
    final snap = elapsed;
    _laps.insert(0, snap);
    _persist();
    notifications?.showStopwatchNotification(
      title: 'ORBIT Flag ${_laps.length}',
      body: isId
          ? 'Putaran tercatat di $formattedTime'
          : 'Lap recorded at $formattedTime',
    );
    notifyListeners();
  }

  void reset() {
    _accumulatedMs = 0;
    _startedAtEpochMs = null;
    _laps.clear();
    _uiTimer?.cancel();
    _uiTimer = null;
    _persist();
    notifyListeners();
  }

  @override
  void dispose() {
    _uiTimer?.cancel();
    super.dispose();
  }
}

/// Persistent timer state shared across tab switches and app minimizes.
class OrbitTimerController extends ChangeNotifier {
  Duration _total = const Duration(minutes: 5);
  Duration _left = const Duration(minutes: 5);
  int? _endAtEpochMs;
  bool _completed = false;
  int _activeDecorIdx = -1;
  int _lastMinuteMark = 0;
  int _finishSignal = 0;
  Timer? _ticker;
  AlarmNotifications? _notifications;
  bool _isId = true;

  Duration get total => _total;
  Duration get left => _left;
  bool get running => _endAtEpochMs != null;
  bool get completed => _completed;
  int get activeDecorIdx => _activeDecorIdx;
  int get finishSignal => _finishSignal;

  void attach({AlarmNotifications? notifications, required bool isId}) {
    _notifications = notifications;
    _isId = isId;
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final totalMs = prefs.getInt('tm_total_ms');
      final leftMs = prefs.getInt('tm_left_ms');
      final endAt = prefs.getInt('tm_end_at_ms');
      final done = prefs.getBool('tm_completed') ?? false;
      if (totalMs != null && totalMs > 0) {
        _total = Duration(milliseconds: totalMs);
      }
      if (endAt != null) {
        final remaining = endAt - DateTime.now().millisecondsSinceEpoch;
        if (remaining > 0) {
          _endAtEpochMs = endAt;
          _left = Duration(milliseconds: remaining);
          _completed = false;
          _startTicker();
        } else {
          _endAtEpochMs = null;
          _left = Duration.zero;
          _completed = true;
        }
      } else if (leftMs != null) {
        _left = Duration(milliseconds: leftMs.clamp(0, _total.inMilliseconds));
        _completed = done && _left == Duration.zero;
      } else {
        _left = _total;
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('tm_total_ms', _total.inMilliseconds);
      await prefs.setInt('tm_left_ms', _left.inMilliseconds);
      await prefs.setBool('tm_completed', _completed);
      if (_endAtEpochMs != null) {
        await prefs.setInt('tm_end_at_ms', _endAtEpochMs!);
      } else {
        await prefs.remove('tm_end_at_ms');
      }
    } catch (_) {}
  }

  void setMinutes(int minutes) {
    _ticker?.cancel();
    _ticker = null;
    OrbitNative.stopSound();
    _notifications?.cancelTimer();
    _total = Duration(minutes: minutes);
    _left = _total;
    _endAtEpochMs = null;
    _completed = false;
    _activeDecorIdx = -1;
    _lastMinuteMark = 0;
    _persist();
    notifyListeners();
  }

  void toggle() {
    if (_completed) {
      reset();
      return;
    }
    if (running) {
      _syncRemaining();
      _endAtEpochMs = null;
      _ticker?.cancel();
      _ticker = null;
      _notifications?.cancelTimer();
      _persist();
      notifyListeners();
      return;
    }
    if (_left <= Duration.zero) _left = _total;
    _endAtEpochMs =
        DateTime.now().millisecondsSinceEpoch + _left.inMilliseconds;
    _completed = false;
    _notifications?.scheduleTimerDone(
      duration: _left,
      title: 'ORBIT Timer',
      body: _isId ? 'Timer selesai' : 'Timer done',
    );
    _startTicker();
    _persist();
    notifyListeners();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      _syncRemaining();
    });
  }

  void _syncRemaining() {
    final endAt = _endAtEpochMs;
    if (endAt == null) return;
    final remainingMs = endAt - DateTime.now().millisecondsSinceEpoch;
    if (remainingMs <= 0) {
      _left = Duration.zero;
      _endAtEpochMs = null;
      _completed = true;
      _ticker?.cancel();
      _ticker = null;
      _finishSignal++;
      HapticFeedback.heavyImpact();
      OrbitNative.playAlarm('Bintang');
      _notifications?.showTimerDoneNow(
        title: 'ORBIT Timer',
        body: _isId ? 'Timer selesai' : 'Timer done',
      );
      _persist();
      notifyListeners();
      return;
    }
    _left = Duration(milliseconds: remainingMs);
    final elapsedMin = (_total - _left).inMinutes;
    if (elapsedMin > _lastMinuteMark && elapsedMin > 0) {
      _lastMinuteMark = elapsedMin;
      _activeDecorIdx = (elapsedMin - 1) % 5;
    }
    notifyListeners();
  }

  void reset() {
    _ticker?.cancel();
    _ticker = null;
    OrbitNative.stopSound();
    _notifications?.cancelTimer();
    _endAtEpochMs = null;
    _completed = false;
    _left = _total;
    _activeDecorIdx = -1;
    _lastMinuteMark = 0;
    _persist();
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
