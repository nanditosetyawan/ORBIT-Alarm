import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'alarm.dart';

typedef AlarmResponseHandler = void Function(String? payload, String? actionId);

class AlarmNotifications {
  AlarmNotifications({required this.onResponse});

  final AlarmResponseHandler onResponse;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool _initializing = false;
  bool _failed = false;

  static const _baseChannelId = 'orbit_alarm_v2';
  static const _timerChannelId = 'orbit_timer_v2';
  static const _stopwatchChannelId = 'orbit_stopwatch_v2';
  static const timerNotificationId = 900001;
  static const stopwatchNotificationId = 900002;

  /// Safe to call repeatedly: a second call while initializing, after a
  /// failure, or after success never re-enters the native plugin.
  Future<String?> initialize() async {
    if (kIsWeb || _ready || _initializing || _failed) return null;
    _initializing = true;
    try {
      return await _initializeOnce();
    } catch (_) {
      _failed = true;
      return null;
    } finally {
      _initializing = false;
    }
  }

  Future<String?> _initializeOnce() async {
    tz_data.initializeTimeZones();
    try {
      final local = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(local));
    } catch (_) {
      // tz.local stays UTC; TZDateTime.from(when, tz.local) below still
      // converts the exact local epoch instant accurately.
    }

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (response) {
        onResponse(response.payload, response.actionId);
      },
    );

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      await android.createNotificationChannel(
        const AndroidNotificationChannel(
          _baseChannelId,
          'Alarm Orbit',
          description: 'Bunyi alarm yang kamu jadwalkan di Orbit',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
      await android.createNotificationChannel(
        const AndroidNotificationChannel(
          _timerChannelId,
          'Timer Orbit',
          description: 'Pengingat saat timer Orbit selesai',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
      await android.createNotificationChannel(
        const AndroidNotificationChannel(
          _stopwatchChannelId,
          'Stopwatch Orbit',
          description: 'Notifikasi aktivitas stopwatch Orbit',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        ),
      );
    }

    _ready = true;
    try {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        return launch?.notificationResponse?.payload;
      }
    } catch (_) {
      // Launch payload is optional; alarms still work without it.
    }
    return null;
  }

  /// Requests all notification, exact-alarm, and full-screen intent
  /// permissions. Returns a user-facing problem or null when ready.
  Future<String?> requestPermissions({bool isId = true}) async {
    if (kIsWeb || !_ready) return null;
    try {
      return await _requestPermissions(isId: isId);
    } catch (_) {
      return isId
          ? 'Izin alarm belum bisa dicek. Alarm tetap tersimpan.'
          : 'Alarm permission could not be checked. Alarm is saved.';
    }
  }

  Future<String?> _requestPermissions({required bool isId}) async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      final notifications = await android.requestNotificationsPermission();
      final exact = await android.requestExactAlarmsPermission();
      await android.requestFullScreenIntentPermission();
      final enabled = await android.areNotificationsEnabled();
      final canExact = await android.canScheduleExactNotifications();
      if (notifications == false || enabled == false) {
        return isId
            ? 'Izin notifikasi mati. Alarm tersimpan, tetapi tidak akan berbunyi sampai izinnya dinyalakan.'
            : 'Notification permission is off. Alarm is saved, but will not ring until enabled.';
      }
      if (exact == false || canExact == false) {
        return isId
            ? 'Izin alarm tepat waktu belum diberikan. Android bisa menunda bunyi alarm.'
            : 'Exact alarm permission is not granted. Android may delay the alarm.';
      }
      return null;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      final granted = await ios.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      if (granted == false) {
        return isId
            ? 'Izin notifikasi mati. Alarm tersimpan, tetapi tidak akan berbunyi sampai izinnya dinyalakan.'
            : 'Notification permission is off. Alarm is saved, but will not ring until enabled.';
      }
    }
    return null;
  }

  String _channelIdFor(AlarmItem alarm) {
    final uri = alarm.soundUri;
    if (uri == null || uri.isEmpty) return _baseChannelId;
    return '${_baseChannelId}_u${uri.hashCode.abs()}';
  }

  NotificationDetails _details(AlarmItem alarm, {bool isId = true}) {
    final uri = alarm.soundUri;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _channelIdFor(alarm),
        uri == null || uri.isEmpty
            ? 'Alarm Orbit'
            : 'Alarm Orbit (${alarm.sound})',
        channelDescription: 'Bunyi alarm yang kamu jadwalkan di Orbit',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
        fullScreenIntent: true,
        ongoing: true,
        autoCancel: false,
        playSound: true,
        sound: uri != null && uri.isNotEmpty
            ? UriAndroidNotificationSound(uri)
            : null,
        enableVibration: true,
        vibrationPattern: Int64List.fromList([0, 500, 250, 500, 250, 800]),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        actions: [
          AndroidNotificationAction(
            'snooze',
            isId
                ? 'Tunda ${alarm.snoozeMinutes} menit'
                : 'Snooze ${alarm.snoozeMinutes} min',
            showsUserInterface: true,
            cancelNotification: true,
          ),
          AndroidNotificationAction(
            'dismiss',
            isId ? 'Matikan' : 'Dismiss',
            showsUserInterface: true,
            cancelNotification: true,
          ),
        ],
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.timeSensitive,
      ),
    );
  }

  int _notificationId(AlarmItem alarm, int slot) => alarm.id * 10 + slot;

  Future<void> cancel(AlarmItem alarm) async {
    if (kIsWeb || !_ready) return;
    for (var slot = 0; slot <= 9; slot++) {
      try {
        await _plugin.cancel(_notificationId(alarm, slot));
      } catch (_) {
        // One bad slot must not stop the rest.
      }
    }
  }

  Future<void> schedule(AlarmItem alarm, {bool isId = true}) async {
    await cancel(alarm);
    if (kIsWeb || !_ready || !alarm.enabled) return;

    final now = DateTime.now();
    if (alarm.days.isEmpty) {
      await _scheduleAt(
        alarm,
        slot: 0,
        when: alarm.nextOccurrence(now),
        match: null,
        isId: isId,
      );
      return;
    }
    for (final day in alarm.days) {
      final probe = AlarmItem(
        id: alarm.id,
        hour: alarm.hour,
        minute: alarm.minute,
        label: alarm.label,
        days: {day},
        enabled: true,
        snoozeMinutes: alarm.snoozeMinutes,
        sound: alarm.sound,
        soundUri: alarm.soundUri,
      );
      await _scheduleAt(
        alarm,
        slot: day,
        when: probe.nextOccurrence(now),
        match: DateTimeComponents.dayOfWeekAndTime,
        isId: isId,
      );
    }
  }

  Future<void> scheduleSnooze(AlarmItem alarm, {bool isId = true}) async {
    if (kIsWeb || !_ready) return;
    await _scheduleAt(
      alarm,
      slot: 8,
      when: DateTime.now().add(Duration(minutes: alarm.snoozeMinutes)),
      match: null,
      isId: isId,
    );
  }

  Future<void> showAlarmNow(AlarmItem alarm, {bool isId = true}) async {
    if (kIsWeb || !_ready) return;
    try {
      await _plugin.show(
        _notificationId(alarm, 9),
        alarm.label.isEmpty ? 'Alarm' : alarm.label,
        isId
            ? 'Sudah ${alarm.timeLabel}. Bangun, orbitmu menunggu.'
            : 'It is ${alarm.timeLabel}. Wake up, your orbit is waiting.',
        _details(alarm, isId: isId),
        payload: 'alarm:${alarm.id}',
      );
    } catch (_) {}
  }

  Future<void> _scheduleAt(
    AlarmItem alarm, {
    required int slot,
    required DateTime when,
    required DateTimeComponents? match,
    required bool isId,
  }) async {
    // Convert from exact local epoch so even if tz.local fell back to UTC,
    // the scheduled instant fires at the user's real device wall-clock time.
    final scheduled = tz.TZDateTime.from(when, tz.local);
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final uri = alarm.soundUri;
    if (android != null && uri != null && uri.isNotEmpty) {
      await android.createNotificationChannel(
        AndroidNotificationChannel(
          _channelIdFor(alarm),
          'Alarm Orbit (${alarm.sound})',
          description: 'Bunyi alarm yang kamu jadwalkan di Orbit',
          importance: Importance.max,
          playSound: true,
          sound: UriAndroidNotificationSound(uri),
          enableVibration: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
    }
    await _plugin.zonedSchedule(
      _notificationId(alarm, slot),
      alarm.label.isEmpty ? 'Alarm' : alarm.label,
      isId
          ? 'Sudah ${alarm.timeLabel}. Bangun, orbitmu menunggu.'
          : 'It is ${alarm.timeLabel}. Wake up, your orbit is waiting.',
      scheduled,
      _details(alarm, isId: isId),
      androidScheduleMode: AndroidScheduleMode.alarmClock,
      matchDateTimeComponents: match,
      payload: 'alarm:${alarm.id}',
    );
  }

  Future<void> scheduleTimerDone({
    required Duration duration,
    required String title,
    required String body,
  }) async {
    if (kIsWeb || !_ready || duration <= Duration.zero) return;
    try {
      await _plugin.cancel(timerNotificationId);
      final when = DateTime.now().add(duration);
      final scheduled = tz.TZDateTime.from(when, tz.local);
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final canExact = await android?.canScheduleExactNotifications() ?? true;
      await _plugin.zonedSchedule(
        timerNotificationId,
        title,
        body,
        scheduled,
        _timerDetails(),
        androidScheduleMode: canExact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'timer:done',
      );
    } catch (_) {}
  }

  Future<void> showTimerDoneNow({
    required String title,
    required String body,
  }) async {
    if (kIsWeb || !_ready) return;
    try {
      await _plugin.show(
        timerNotificationId,
        title,
        body,
        _timerDetails(),
        payload: 'timer:done',
      );
    } catch (_) {}
  }

  Future<void> showStopwatchNotification({
    required String title,
    required String body,
  }) async {
    if (kIsWeb || !_ready) return;
    try {
      await _plugin.show(
        stopwatchNotificationId,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _stopwatchChannelId,
            'Stopwatch Orbit',
            channelDescription: 'Notifikasi aktivitas stopwatch Orbit',
            importance: Importance.max,
            priority: Priority.max,
            playSound: true,
            enableVibration: true,
            autoCancel: true,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        payload: 'stopwatch:trigger',
      );
    } catch (_) {}
  }

  NotificationDetails _timerDetails() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        _timerChannelId,
        'Timer Orbit',
        channelDescription: 'Pengingat saat timer Orbit selesai',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
        fullScreenIntent: true,
        playSound: true,
        enableVibration: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.timeSensitive,
      ),
    );
  }

  Future<void> cancelTimer() async {
    if (kIsWeb || !_ready) return;
    try {
      await _plugin.cancel(timerNotificationId);
    } catch (_) {}
  }

  Future<void> syncAll(List<AlarmItem> alarms, {bool isId = true}) async {
    for (final alarm in alarms) {
      try {
        await schedule(alarm, isId: isId);
      } catch (_) {
        // A scheduling failure shows as a banner, never a load failure.
      }
    }
  }
}
