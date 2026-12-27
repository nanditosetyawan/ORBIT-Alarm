import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'alarm.dart';
import 'alarm_notifications.dart';
import 'orbit_native.dart';
import 'pages.dart';
import 'timers_controller.dart';
import 'toys.dart';

final ValueNotifier<String?> orbitCrash = ValueNotifier<String?>(null);

void main() {
  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      FlutterError.onError = (details) {
        orbitCrash.value = '${details.exception}\n${details.stack}';
        FlutterError.presentError(details);
      };
      ui.PlatformDispatcher.instance.onError = (error, stack) {
        orbitCrash.value = '$error\n$stack';
        return true;
      };
      ErrorWidget.builder = (details) => const Material(
        color: Color(0xFF050505),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'ORBIT lagi bermasalah di bagian ini. Tutup lalu buka lagi ya.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
          ),
        ),
      );
      runApp(const OrbitApp());
    },
    (error, stack) {
      orbitCrash.value = '$error\n$stack';
    },
  );
}

const _coral = Color(0xFFFF5A4E);
const _cyan = Color(0xFF35C4DC);
const _lime = Color(0xFFB7F04A);
const _yellow = Color(0xFFFFC94D);
const _violet = Color(0xFF9B7BFF);
const _toyColors = [_coral, _cyan, _lime, _yellow, _violet];

class OrbitApp extends StatefulWidget {
  const OrbitApp({super.key});

  @override
  State<OrbitApp> createState() => _OrbitAppState();
}

class _OrbitAppState extends State<OrbitApp> {
  ThemeMode _themeMode = ThemeMode.system;
  AppLanguage _language = AppLanguage.id;

  Future<void> _setLanguage(AppLanguage language) async {
    setState(() => _language = language);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', language.name);
  }

  Future<void> _setTheme(ThemeMode mode) async {
    setState(() => _themeMode = mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeMode', mode.name);
  }

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      final saved = prefs.getString('themeMode');
      final mode = ThemeMode.values.where((m) => m.name == saved).firstOrNull;
      final lang = AppLanguage.values
          .where((l) => l.name == prefs.getString('language'))
          .firstOrNull;
      if (mounted) {
        setState(() {
          if (mode != null) _themeMode = mode;
          if (lang != null) _language = lang;
        });
      }
    });
  }

  ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final ink = dark ? Colors.white : const Color(0xFF111111);
    final paper = dark ? const Color(0xFF050505) : Colors.white;
    final surface = dark ? const Color(0xFF171717) : const Color(0xFFF4F4F1);
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      brightness: brightness,
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _coral,
        brightness: brightness,
        surface: surface,
        onSurface: ink,
      ),
      textTheme: TextTheme(
        displayLarge: TextStyle(
          color: ink,
          fontSize: 88,
          height: 0.95,
          fontWeight: FontWeight.w800,
          letterSpacing: -3,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        headlineMedium: TextStyle(
          color: ink,
          fontSize: 28,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
        titleLarge: TextStyle(
          color: ink,
          fontSize: 21,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: TextStyle(color: ink, fontSize: 16, height: 1.35),
        bodyMedium: TextStyle(
          color: dark ? const Color(0xFFBDBDBD) : const Color(0xFF595959),
          fontSize: 14,
          height: 1.35,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: ink, width: 2),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: paper,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: paper,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ink,
        contentTextStyle: TextStyle(color: paper, fontSize: 15),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ORBIT Alarm',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: _themeMode,
      builder: (context, child) => ValueListenableBuilder<String?>(
        valueListenable: orbitCrash,
        builder: (context, crash, _) => crash == null
            ? (child ?? const SizedBox.shrink())
            : Material(
                color: const Color(0xFF050505),
                child: SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: SelectableText(
                      'ORBIT error (screenshot ini):\n\n$crash',
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                ),
              ),
      ),
      home: AlarmHome(
        themeMode: _themeMode,
        onThemeChanged: _setTheme,
        language: _language,
        onLanguageChanged: _setLanguage,
      ),
    );
  }
}

class AlarmHome extends StatefulWidget {
  const AlarmHome({
    super.key,
    required this.themeMode,
    required this.onThemeChanged,
    required this.language,
    required this.onLanguageChanged,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;
  final AppLanguage language;
  final ValueChanged<AppLanguage> onLanguageChanged;

  @override
  State<AlarmHome> createState() => _AlarmHomeState();
}

class _AlarmHomeState extends State<AlarmHome> {
  late final AlarmNotifications _notifications;
  late final OrbitStopwatchController _stopwatch;
  late final OrbitTimerController _timerCtrl;
  List<AlarmItem> _alarms = [];
  final Map<int, DateTime> _snoozeTargets = {};
  bool _loading = true;
  String? _loadError;
  String? _permissionProblem;
  DateTime _now = DateTime.now();
  Timer? _timer;
  String? _lastFiredKey;
  String? _pendingPayload;
  OrbitPage _page = OrbitPage.alarm;
  bool _drawerOpen = false;
  bool _ringingOpen = false;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  bool get _isId => widget.language.isId;

  @override
  void initState() {
    super.initState();
    OrbitNative.startShakeListening();
    _notifications = AlarmNotifications(onResponse: _handleResponse);
    _stopwatch = OrbitStopwatchController();
    _timerCtrl = OrbitTimerController();
    _timerCtrl.attach(notifications: _notifications, isId: _isId);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
      _checkForegroundAlarm();
    });
    _load();
  }

  @override
  void didUpdateWidget(AlarmHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    _timerCtrl.attach(notifications: _notifications, isId: _isId);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _stopwatch.dispose();
    _timerCtrl.dispose();
    OrbitNative.stopShakeListening();
    super.dispose();
  }

  bool _loadStarted = false;

  /// Loads alarms first and always shows them. Notification setup runs after,
  /// isolated, so a plugin failure can never hide alarms or loop on retry.
  Future<void> _load() async {
    if (_loadStarted) return;
    _loadStarted = true;
    try {
      final prefs = await SharedPreferences.getInstance().timeout(
        const Duration(seconds: 5),
      );
      final raw = prefs.getStringList('alarms');
      if (raw == null) {
        _alarms = [
          const AlarmItem(
            id: 1,
            hour: 6,
            minute: 30,
            label: 'Contoh, ketuk untuk ubah',
            days: {1, 2, 3, 4, 5},
            enabled: false,
          ),
        ];
        await _save();
      } else {
        _alarms = [];
        for (final item in raw) {
          try {
            _alarms.add(AlarmItem.fromJson(jsonDecode(item)));
          } catch (_) {
            // Skip one corrupt entry instead of losing every alarm.
          }
        }
      }
    } catch (_) {
      if (_alarms.isEmpty) {
        _alarms = [
          const AlarmItem(
            id: 1,
            hour: 6,
            minute: 30,
            label: 'Contoh, ketuk untuk ubah',
            days: {1, 2, 3, 4, 5},
            enabled: false,
          ),
        ];
      }
      if (mounted) {
        setState(
          () => _loadError = _isId
              ? 'Penyimpanan alarm bermasalah. Alarm contoh ditampilkan, perubahan mungkin tidak tersimpan.'
              : 'Alarm storage had an issue. Sample alarm shown; edits may not save.',
        );
      }
    }
    _sortAlarms();
    await _stopwatch.load();
    await _timerCtrl.load();
    if (!mounted) return;
    setState(() => _loading = false);
    try {
      final launchPayload = await _notifications.initialize();
      final permProblem = await _notifications.requestPermissions(isId: _isId);
      await OrbitNative.requestStartupPermissions();
      await _notifications.syncAll(_alarms, isId: _isId);
      if (!mounted) return;
      if (permProblem != null) {
        setState(() => _permissionProblem = permProblem);
      }
      final payload = launchPayload ?? _pendingPayload;
      if (payload != null) _showRingingForPayload(payload);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _permissionProblem = _isId
            ? 'Notifikasi alarm belum siap. Alarm tetap tampil dan bisa diubah.'
            : 'Alarm notifications are not ready yet. Alarms still show and can be edited.',
      );
    }
  }

  void _sortAlarms() {
    _alarms = [..._alarms];
    _alarms.sort((a, b) {
      final byTime = (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance().timeout(
        const Duration(seconds: 5),
      );
      await prefs.setStringList(
        'alarms',
        _alarms.map((alarm) => jsonEncode(alarm.toJson())).toList(),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _loadError = _isId
              ? 'Alarm belum tersimpan ke penyimpanan. Coba ubah lagi sebentar.'
              : 'Could not save alarms to storage. Try again shortly.',
        );
      }
    }
  }

  void _handleResponse(String? payload, String? actionId) {
    if (_loading) {
      _pendingPayload = payload;
      return;
    }
    if (payload == 'timer:done') {
      setState(() => _page = OrbitPage.timer);
      return;
    }
    final alarm = _alarmForPayload(payload);
    if (alarm == null) return;
    if (actionId == 'snooze') {
      _snooze(alarm);
    } else if (actionId == 'dismiss') {
      _dismiss(alarm);
    } else {
      _showRinging(alarm);
    }
  }

  AlarmItem? _alarmForPayload(String? payload) {
    final id = int.tryParse(payload?.split(':').last ?? '');
    return _alarms.where((alarm) => alarm.id == id).firstOrNull;
  }

  void _showRingingForPayload(String payload) {
    if (payload == 'timer:done') {
      setState(() => _page = OrbitPage.timer);
      return;
    }
    final alarm = _alarmForPayload(payload);
    if (alarm != null) _showRinging(alarm);
  }

  void _checkForegroundAlarm() {
    if (_loading || _ringingOpen) return;
    // Check active snoozes first so snooze minutes work reliably in foreground.
    for (final entry in _snoozeTargets.entries.toList()) {
      if (!_now.isBefore(entry.value)) {
        _snoozeTargets.remove(entry.key);
        final snoozed = _alarms.where((a) => a.id == entry.key).firstOrNull;
        if (snoozed != null) {
          HapticFeedback.heavyImpact();
          _notifications.showAlarmNow(snoozed, isId: _isId);
          _showRinging(snoozed);
          return;
        }
      }
    }
    if (_now.second > 2) return;
    for (final alarm in _alarms.where((alarm) => alarm.enabled)) {
      if (alarm.hour != _now.hour || alarm.minute != _now.minute) continue;
      if (alarm.days.isNotEmpty && !alarm.days.contains(_now.weekday)) {
        continue;
      }
      final key =
          '${alarm.id}-${_now.year}-${_now.month}-${_now.day}-${_now.hour}-${_now.minute}';
      if (_lastFiredKey == key) return;
      _lastFiredKey = key;
      HapticFeedback.heavyImpact();
      _notifications.showAlarmNow(alarm, isId: _isId);
      _showRinging(alarm);
      return;
    }
  }

  Future<void> _showRinging(AlarmItem alarm) async {
    if (!mounted || _ringingOpen) return;
    _ringingOpen = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => _RingingDialog(
          alarm: alarm,
          language: widget.language,
          onThemeToggle: _toggleBrightness,
          onSnooze: () {
            Navigator.pop(context);
            _snooze(alarm);
          },
          onDismiss: () {
            Navigator.pop(context);
            _dismiss(alarm);
          },
        ),
      );
    } finally {
      _ringingOpen = false;
    }
  }

  Future<void> _snooze(AlarmItem alarm) async {
    _snoozeTargets[alarm.id] =
        DateTime.now().add(Duration(minutes: alarm.snoozeMinutes));
    try {
      await _notifications.scheduleSnooze(alarm, isId: _isId);
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isId
              ? 'Ditunda. Berbunyi lagi dalam ${alarm.snoozeMinutes} menit.'
              : 'Snoozed. Ringing again in ${alarm.snoozeMinutes} minutes.',
        ),
      ),
    );
  }

  Future<void> _dismiss(AlarmItem alarm) async {
    if (alarm.days.isEmpty && alarm.enabled) {
      await _replaceAlarm(alarm.copyWith(enabled: false), askPermission: false);
    }
  }

  Future<void> _replaceAlarm(
    AlarmItem alarm, {
    bool askPermission = true,
  }) async {
    if (alarm.enabled && askPermission) {
      final problem = await _notifications.requestPermissions(isId: _isId);
      if (mounted) setState(() => _permissionProblem = problem);
    }
    setState(() {
      final index = _alarms.indexWhere((item) => item.id == alarm.id);
      if (index == -1) {
        _alarms = [..._alarms, alarm];
      } else {
        _alarms = [..._alarms]..[index] = alarm;
      }
      _sortAlarms();
    });
    await _save();
    try {
      await _notifications.schedule(alarm, isId: _isId);
    } catch (_) {
      if (mounted) {
        setState(() {
          _permissionProblem = _isId
              ? 'Alarm tersimpan, tetapi gagal dijadwalkan ke sistem. Coba aktifkan ulang alarmnya.'
              : 'Alarm saved, but system scheduling failed. Try toggling it again.';
        });
      }
    }
  }

  Future<void> _deleteAlarm(AlarmItem alarm) async {
    final index = _alarms.indexWhere((item) => item.id == alarm.id);
    setState(
      () => _alarms = _alarms.where((item) => item.id != alarm.id).toList(),
    );
    await _save();
    try {
      await _notifications.cancel(alarm);
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isId
              ? 'Alarm ${alarm.timeLabel} dihapus.'
              : 'Alarm ${alarm.timeLabel} deleted.',
        ),
        action: SnackBarAction(
          label: _isId ? 'Urungkan' : 'Undo',
          onPressed: () async {
            setState(() {
              _alarms = [..._alarms]
                ..insert(math.min(index, _alarms.length), alarm);
              _sortAlarms();
            });
            await _save();
            try {
              await _notifications.schedule(alarm, isId: _isId);
            } catch (_) {}
          },
        ),
      ),
    );
  }

  Future<void> _openEditor([AlarmItem? existing]) async {
    final result = await showModalBottomSheet<AlarmItem>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      barrierColor: Colors.black.withValues(alpha: .45),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (context) =>
          AlarmEditor(existing: existing, language: widget.language),
    );
    if (result != null) await _replaceAlarm(result);
  }

  AlarmItem? get _nextAlarm {
    final enabled = _alarms.where((alarm) => alarm.enabled).toList();
    if (enabled.isEmpty) return null;
    enabled.sort(
      (a, b) => a.nextOccurrence(_now).compareTo(b.nextOccurrence(_now)),
    );
    return enabled.first;
  }

  String get _nextAlarmText {
    final alarm = _nextAlarm;
    if (alarm == null) {
      return _isId ? 'Belum ada alarm aktif' : 'No active alarms';
    }
    final when = alarm.nextOccurrence(_now);
    final diff = when.difference(_now);
    final label = alarm.label.isEmpty ? 'Alarm' : alarm.label;
    if (diff.inMinutes < 60) {
      return _isId
          ? '$label berbunyi ${diff.inMinutes + 1} menit lagi'
          : '$label rings in ${diff.inMinutes + 1} min';
    }
    if (diff.inHours < 24) {
      return _isId
          ? '$label berbunyi ${diff.inHours} jam ${diff.inMinutes % 60} menit lagi'
          : '$label rings in ${diff.inHours}h ${diff.inMinutes % 60}m';
    }
    return _isId
        ? '$label · berikutnya ${alarm.timeLabel}'
        : '$label · next at ${alarm.timeLabel}';
  }

  String get _dateText {
    const daysId = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    const daysEn = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const monthsId = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    const monthsEn = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final days = _isId ? daysId : daysEn;
    final months = _isId ? monthsId : monthsEn;
    return '${days[_now.weekday - 1]}, ${_now.day} ${months[_now.month - 1]} ${_now.year}';
  }

  void _toggleBrightness() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    HapticFeedback.selectionClick();
    widget.onThemeChanged(dark ? ThemeMode.light : ThemeMode.dark);
  }

  Widget _themeToggleButton(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: dark
          ? (_isId ? 'Mode putih' : 'Light mode')
          : (_isId ? 'Mode hitam' : 'Dark mode'),
      onPressed: _toggleBrightness,
      icon: Icon(dark ? Icons.wb_sunny_outlined : Icons.nightlight_round),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final clock =
        '${_now.hour.toString().padLeft(2, '0')}:${_now.minute.toString().padLeft(2, '0')}';
    final seconds = _now.second.toString().padLeft(2, '0');
    final trailing = _themeToggleButton(context);

    Widget pageBody = _page == OrbitPage.stopwatch
        ? StopwatchPage(
            language: widget.language,
            onMenu: () => _scaffoldKey.currentState?.openDrawer(),
            controller: _stopwatch,
            notifications: _notifications,
            trailing: trailing,
          )
        : _page == OrbitPage.timer
        ? TimerPage(
            language: widget.language,
            onMenu: () => _scaffoldKey.currentState?.openDrawer(),
            controller: _timerCtrl,
            trailing: trailing,
          )
        : _page == OrbitPage.settings
        ? SettingsPage(
            language: widget.language,
            themeMode: widget.themeMode,
            onMenu: () => _scaffoldKey.currentState?.openDrawer(),
            onLanguage: widget.onLanguageChanged,
            onTheme: widget.onThemeChanged,
            onSelectPage: (page) => setState(() => _page = page),
            trailing: trailing,
          )
        : SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: _loading
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const OrbitToy(
                              kind: ToyKind.orb,
                              size: 92,
                              label: 'Bulan kecil',
                              color: _cyan,
                              secondary: _lime,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _isId
                                  ? 'Menyiapkan orbitmu'
                                  : 'Preparing your orbit',
                            ),
                          ],
                        ),
                      )
                    : ValueListenableBuilder<bool>(
                        valueListenable: orbitToyPointerActive,
                        builder: (context, toyActive, _) => ListView(
                          physics: toyActive
                              ? const NeverScrollableScrollPhysics()
                              : const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
                          children: [
                          OrbitHeader(
                            onMenu: () =>
                                _scaffoldKey.currentState?.openDrawer(),
                            trailing: trailing,
                          ),
                          const SizedBox(height: 26),
                          Text(_dateText, style: theme.textTheme.bodyMedium),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    clock,
                                    style: theme.textTheme.displayLarge,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                seconds,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: _coral,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(_nextAlarmText, style: theme.textTheme.bodyLarge),
                          const SizedBox(height: 8),
                          const _OrbitStage(),
                          Center(
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.mediumImpact();
                                OrbitNative.triggerShake();
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                child: Text(
                                  widget.language.menuHint,
                                  style: theme.textTheme.bodyMedium,
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 30),
                          if (_loadError != null) ...[
                            _ProblemBanner(
                              text: _loadError!,
                              actionLabel: _isId ? 'Tutup' : 'Close',
                              onAction: () => setState(() => _loadError = null),
                            ),
                            const SizedBox(height: 16),
                          ],
                          if (_permissionProblem != null) ...[
                            _ProblemBanner(
                              text: _permissionProblem!,
                              actionLabel: _isId ? 'Coba lagi' : 'Retry',
                              onAction: () async {
                                final problem = await _notifications
                                    .requestPermissions(isId: _isId);
                                if (mounted) {
                                  setState(() => _permissionProblem = problem);
                                }
                                if (problem == null) {
                                  await _notifications.syncAll(
                                    _alarms,
                                    isId: _isId,
                                  );
                                }
                              },
                            ),
                            const SizedBox(height: 16),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  widget.language.yourAlarms,
                                  style: theme.textTheme.headlineMedium,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                '${_alarms.where((a) => a.enabled).length} ${_isId ? 'aktif' : 'active'}',
                                style: theme.textTheme.bodyMedium,
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          if (_alarms.isEmpty)
                            _EmptyAlarms(
                              isId: _isId,
                              onAdd: () => _openEditor(),
                            )
                          else
                            for (var i = 0; i < _alarms.length; i++) ...[
                              _AlarmCard(
                                alarm: _alarms[i],
                                isId: _isId,
                                color: _toyColors[i % _toyColors.length],
                                onTap: () => _openEditor(_alarms[i]),
                                onToggle: (enabled) => _replaceAlarm(
                                  _alarms[i].copyWith(enabled: enabled),
                                ),
                                onDelete: () => _deleteAlarm(_alarms[i]),
                              ),
                              const SizedBox(height: 12),
                            ],
                        ],
                      ),
                    ),
              ),
            ),
          );

    if (_drawerOpen && !MediaQuery.disableAnimationsOf(context)) {
      pageBody = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: pageBody,
      );
    }

    return Scaffold(
      key: _scaffoldKey,
      drawerScrimColor: Colors.black.withValues(alpha: .48),
      onDrawerChanged: (opened) {
        if (_drawerOpen != opened) setState(() => _drawerOpen = opened);
      },
      drawer: OrbitDrawer(
        page: _page,
        language: widget.language,
        onSelect: (page) {
          setState(() => _page = page);
          _scaffoldKey.currentState?.closeDrawer();
        },
      ),
      floatingActionButton: _loading || _page != OrbitPage.alarm
          ? null
          : SquishyButton(
              label: widget.language.newAlarm,
              icon: Icons.add_rounded,
              compact: true,
              onPressed: () => _openEditor(),
            ),
      body: pageBody,
    );
  }
}

class _RingingDialog extends StatefulWidget {
  const _RingingDialog({
    required this.alarm,
    required this.language,
    required this.onThemeToggle,
    required this.onSnooze,
    required this.onDismiss,
  });

  final AlarmItem alarm;
  final AppLanguage language;
  final VoidCallback onThemeToggle;
  final VoidCallback onSnooze;
  final VoidCallback onDismiss;

  @override
  State<_RingingDialog> createState() => _RingingDialogState();
}

class _RingingDialogState extends State<_RingingDialog> {
  int _burst = 0;
  OrbitBurst? _burstEvent;
  int _shakeJump = 0;
  bool _escalated = false;
  Timer? _pulseTimer;
  Timer? _escalateTimer;
  Timer? _autoSnoozeTimer;
  final _neighborSignal = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    OrbitNative.setLockscreenFlags(true);
    OrbitNative.playAlarm(widget.alarm.soundUri ?? widget.alarm.sound);
    _pulseTimer = Timer.periodic(const Duration(milliseconds: 1400), (_) {
      if (!mounted) return;
      if (!MediaQuery.disableAnimationsOf(context)) {
        HapticFeedback.heavyImpact();
      }
      setState(() => _burst++);
    });
    _escalateTimer = Timer(const Duration(seconds: 45), () {
      if (mounted) setState(() => _escalated = true);
    });
    _autoSnoozeTimer = Timer(const Duration(minutes: 3), () {
      if (mounted) _handleSnooze();
    });
  }

  @override
  void dispose() {
    _pulseTimer?.cancel();
    _escalateTimer?.cancel();
    _autoSnoozeTimer?.cancel();
    _neighborSignal.dispose();
    OrbitNative.stopSound();
    OrbitNative.setLockscreenFlags(false);
    super.dispose();
  }

  void _handleSnooze() {
    OrbitNative.stopSound();
    widget.onSnooze();
  }

  void _handleDismiss() {
    OrbitNative.stopSound();
    widget.onDismiss();
  }

  void _sparkle(Color c, [Offset? frac]) {
    setState(() {
      _burstEvent = OrbitBurst(id: ++_burst, color: c, originFraction: frac);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return PopScope(
      canPop: false,
      child: Dialog.fullscreen(
        backgroundColor: theme.scaffoldBackgroundColor,
        child: Stack(
          children: [
            Positioned.fill(
              child: OrbitFireworks(
                burstSignal: _burst,
                burstEvent: _burstEvent,
                ambientIntervalMs: _escalated ? 750 : 1500,
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                child: Column(
                  children: [
                    OrbitHeader(
                      onMenu: () {
                        HapticFeedback.mediumImpact();
                        setState(() => _shakeJump++);
                      },
                      trailing: IconButton(
                        onPressed: widget.onThemeToggle,
                        icon: Icon(
                          dark
                              ? Icons.wb_sunny_outlined
                              : Icons.nightlight_round,
                        ),
                      ),
                    ),
                    const Spacer(),
                    SizedBox(
                      height: 270,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          CustomPaint(
                            size: const Size(330, 220),
                            painter: _OrbitRingPainter(dark: dark),
                          ),
                          OrbitToy(
                            kind: ToyKind.planet,
                            size: 196,
                            label: 'Planet alarm',
                            ringing: true,
                            agitation: _escalated ? 1.0 : 0.45,
                            jumpSignal: _shakeJump,
                            neighborSignal: _neighborSignal,
                            onSparkle: (c) =>
                                _sparkle(c, const Offset(0.5, 0.42)),
                          ),
                          Positioned(
                            left: 6,
                            top: 18,
                            child: OrbitToy(
                              kind: ToyKind.star,
                              asset: 'assets/svg/bintang-berbunyi.svg',
                              size: 56,
                              label: 'Bintang berbunyi',
                              color: _yellow,
                              secondary: _coral,
                              jumpSignal: _shakeJump,
                              neighborSignal: _neighborSignal,
                              onSparkle: (c) =>
                                  _sparkle(c, const Offset(0.14, 0.30)),
                            ),
                          ),
                          Positioned(
                            right: 8,
                            top: 14,
                            child: OrbitToy(
                              kind: ToyKind.orb,
                              asset: 'assets/svg/bulan-cyan-berbunyi.svg',
                              size: 52,
                              label: 'Bulan berbunyi',
                              color: _cyan,
                              secondary: _lime,
                              jumpSignal: _shakeJump,
                              neighborSignal: _neighborSignal,
                              onSparkle: (c) =>
                                  _sparkle(c, const Offset(0.86, 0.30)),
                            ),
                          ),
                          Positioned(
                            left: 12,
                            bottom: 12,
                            child: OrbitToy(
                              kind: ToyKind.capsule,
                              asset: 'assets/svg/kapsul-berbunyi.svg',
                              size: 62,
                              label: 'Kapsul berbunyi',
                              color: _lime,
                              secondary: _violet,
                              jumpSignal: _shakeJump,
                              neighborSignal: _neighborSignal,
                              onSparkle: (c) =>
                                  _sparkle(c, const Offset(0.16, 0.56)),
                            ),
                          ),
                          Positioned(
                            right: 10,
                            bottom: 16,
                            child: OrbitToy(
                              kind: ToyKind.torus,
                              asset: 'assets/svg/torus-violet-berbunyi.svg',
                              size: 58,
                              label: 'Torus berbunyi',
                              color: _violet,
                              secondary: _cyan,
                              jumpSignal: _shakeJump,
                              neighborSignal: _neighborSignal,
                              onSparkle: (c) =>
                                  _sparkle(c, const Offset(0.84, 0.54)),
                            ),
                          ),
                          Positioned(
                            right: 82,
                            bottom: 0,
                            child: OrbitToy(
                              kind: ToyKind.blob,
                              asset: 'assets/svg/blob-coral-berbunyi.svg',
                              size: 48,
                              label: 'Blob berbunyi',
                              color: _coral,
                              secondary: _yellow,
                              jumpSignal: _shakeJump,
                              neighborSignal: _neighborSignal,
                              onSparkle: (c) =>
                                  _sparkle(c, const Offset(0.68, 0.60)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      widget.alarm.timeLabel,
                      style: theme.textTheme.displayLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.language.wakeUp,
                      style: theme.textTheme.headlineMedium,
                      textAlign: TextAlign.center,
                    ),
                    if (widget.alarm.label.isNotEmpty &&
                        widget.alarm.label != 'Alarm') ...[
                      const SizedBox(height: 4),
                      Text(
                        widget.alarm.label,
                        style: theme.textTheme.bodyLarge,
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const Spacer(),
                    Row(
                      children: [
                        Expanded(
                          child: SquishyPill(
                            label: widget.language.snoozeLabel(
                              widget.alarm.snoozeMinutes,
                            ),
                            color: _lime,
                            textColor: Colors.black,
                            onPressed: _handleSnooze,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SquishyPill(
                            label: widget.language.dismissAlarm,
                            color: _coral,
                            textColor: Colors.white,
                            onPressed: _handleDismiss,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrbitStage extends StatefulWidget {
  const _OrbitStage();

  @override
  State<_OrbitStage> createState() => _OrbitStageState();
}

class _OrbitStageState extends State<_OrbitStage> {
  int _burstSignal = 0;
  OrbitBurst? _burstEvent;
  final _neighborSignal = ValueNotifier<int>(0);

  @override
  void dispose() {
    _neighborSignal.dispose();
    super.dispose();
  }

  void _emit(Color color, Offset frac, {bool big = false}) {
    setState(() {
      _burstEvent = OrbitBurst(
        id: ++_burstSignal,
        color: color,
        originFraction: frac,
        big: big,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 292,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: OrbitFireworks(
              burstSignal: _burstSignal,
              burstEvent: _burstEvent,
            ),
          ),
          CustomPaint(
            size: const Size(360, 250),
            painter: _OrbitRingPainter(dark: dark),
          ),
          OrbitToy(
            kind: ToyKind.planet,
            size: 218,
            label: 'Planet alarm koral',
            neighborSignal: _neighborSignal,
            onPoke: () => _emit(_coral, const Offset(0.5, 0.45), big: true),
          ),
          Positioned(
            left: 2,
            top: 18,
            child: OrbitToy(
              kind: ToyKind.star,
              size: 68,
              label: 'Bintang kuning',
              color: _yellow,
              secondary: _coral,
              neighborSignal: _neighborSignal,
              onSparkle: (c) => _emit(c, const Offset(0.14, 0.18)),
            ),
          ),
          Positioned(
            right: 0,
            top: 8,
            child: OrbitToy(
              kind: ToyKind.orb,
              size: 78,
              label: 'Bulan cyan',
              color: _cyan,
              secondary: _lime,
              neighborSignal: _neighborSignal,
              onSparkle: (c) => _emit(c, const Offset(0.86, 0.18)),
            ),
          ),
          Positioned(
            left: 0,
            bottom: 2,
            child: OrbitToy(
              kind: ToyKind.capsule,
              size: 92,
              label: 'Kapsul lime dan ungu',
              color: _lime,
              secondary: _violet,
              neighborSignal: _neighborSignal,
              onSparkle: (c) => _emit(c, const Offset(0.14, 0.82)),
            ),
          ),
          Positioned(
            right: 2,
            bottom: 0,
            child: OrbitToy(
              kind: ToyKind.torus,
              size: 82,
              label: 'Cincin ungu',
              color: _violet,
              secondary: _cyan,
              neighborSignal: _neighborSignal,
              onSparkle: (c) => _emit(c, const Offset(0.86, 0.82)),
            ),
          ),
          Positioned(
            right: 76,
            bottom: 28,
            child: OrbitToy(
              kind: ToyKind.blob,
              size: 58,
              label: 'Blob koral',
              color: _coral,
              secondary: _yellow,
              neighborSignal: _neighborSignal,
              onSparkle: (c) => _emit(c, const Offset(0.72, 0.78)),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrbitRingPainter extends CustomPainter {
  const _OrbitRingPainter({required this.dark});

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = (dark ? Colors.white : Colors.black).withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-0.22);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: size.width, height: 150),
      paint,
    );
    canvas.rotate(0.5);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: size.width * 0.82,
        height: 205,
      ),
      paint..color = paint.color.withValues(alpha: 0.08),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OrbitRingPainter oldDelegate) => dark != oldDelegate.dark;
}

class _AlarmCard extends StatelessWidget {
  const _AlarmCard({
    required this.alarm,
    required this.isId,
    required this.color,
    required this.onTap,
    required this.onToggle,
    required this.onDelete,
  });

  final AlarmItem alarm;
  final bool isId;
  final Color color;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ink = dark ? Colors.white : const Color(0xFF111111);
    return Dismissible(
      key: ValueKey('alarm-${alarm.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        decoration: BoxDecoration(
          color: _coral,
          borderRadius: BorderRadius.circular(28),
        ),
        child: const Icon(Icons.delete_rounded, color: Colors.black),
      ),
      child: Material(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(28),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
            child: Row(
              children: [
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: alarm.enabled ? color : ink.withValues(alpha: 0.22),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        alarm.timeLabel,
                        style: TextStyle(
                          color: ink.withValues(
                            alpha: alarm.enabled ? 1 : 0.48,
                          ),
                          fontSize: 42,
                          height: 1,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.4,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        alarm.label,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${alarm.repeatLabelFor(isId: isId)} · ${isId ? 'tunda' : 'snooze'} ${alarm.snoozeMinutes} ${isId ? 'mnt' : 'min'}',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                SquishySwitch(value: alarm.enabled, onChanged: onToggle),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyAlarms extends StatelessWidget {
  const _EmptyAlarms({required this.isId, required this.onAdd});

  final bool isId;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        children: [
          const OrbitToy(
            kind: ToyKind.blob,
            size: 84,
            label: 'Blob koral',
            color: _coral,
            secondary: _yellow,
          ),
          const SizedBox(height: 10),
          Text(
            isId ? 'Belum ada alarm' : 'No alarms yet',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            isId
                ? 'Buat satu alarm, lalu ORBIT yang mengingat jamnya.'
                : 'Create an alarm, and ORBIT will keep the time.',
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          SquishyButton(
            label: isId ? 'Buat alarm pertama' : 'Create first alarm',
            icon: Icons.add_rounded,
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }
}

class _ProblemBanner extends StatelessWidget {
  const _ProblemBanner({
    required this.text,
    required this.actionLabel,
    required this.onAction,
  });

  final String text;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _yellow,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: Colors.black),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Colors.black, height: 1.35),
            ),
          ),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(foregroundColor: Colors.black),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

class AlarmEditor extends StatefulWidget {
  const AlarmEditor({
    super.key,
    this.existing,
    this.language = AppLanguage.id,
  });

  final AlarmItem? existing;
  final AppLanguage language;

  @override
  State<AlarmEditor> createState() => _AlarmEditorState();
}

class _AlarmEditorState extends State<AlarmEditor>
    with SingleTickerProviderStateMixin {
  late TimeOfDay _time;
  late final TextEditingController _label;
  late Set<int> _days;
  late int _snoozeMinutes;
  late bool _enabled;
  late String _sound;
  String? _soundUri;
  late final AnimationController _waveCtrl;
  Timer? _previewTimer;
  bool _previewing = false;

  bool get _isId => widget.language.isId;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final now = DateTime.now().add(const Duration(hours: 1));
    _time = existing == null
        ? TimeOfDay(hour: now.hour, minute: 0)
        : TimeOfDay(hour: existing.hour, minute: existing.minute);
    _label = TextEditingController(text: existing?.label ?? '');
    _days = {...?existing?.days};
    _snoozeMinutes = existing?.snoozeMinutes ?? 5;
    _enabled = existing?.enabled ?? true;
    _sound = existing?.sound ?? 'Default';
    _soundUri = existing?.soundUri;
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
  }

  @override
  void dispose() {
    _previewTimer?.cancel();
    _waveCtrl.dispose();
    OrbitNative.stopSound();
    _label.dispose();
    super.dispose();
  }

  void _startPreview(String source) {
    _previewTimer?.cancel();
    OrbitNative.previewSound(source);
    if (!MediaQuery.disableAnimationsOf(context)) {
      _waveCtrl.repeat(reverse: true);
    }
    setState(() => _previewing = true);
    _previewTimer = Timer(const Duration(milliseconds: 4200), () {
      if (!mounted) return;
      _waveCtrl.stop();
      _waveCtrl.reset();
      setState(() => _previewing = false);
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _openSoundPicker() async {
    await showModalBottomSheet<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .45),
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final name in ['Default', 'Planet', 'Bintang', 'Kapsul'])
              ListTile(
                leading: const Icon(Icons.graphic_eq_rounded, color: _coral),
                title: Text(name),
                trailing: (_soundUri == null && name == _sound)
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () {
                  setState(() {
                    _sound = name;
                    _soundUri = null;
                  });
                  _startPreview(name);
                  Navigator.pop(sheetCtx);
                },
              ),
            ListTile(
              leading: const Icon(Icons.audio_file_rounded, color: _cyan),
              title: Text(
                _isId ? 'Pilih file suara...' : 'Choose sound file...',
              ),
              subtitle: _soundUri != null
                  ? Text(_sound, maxLines: 1, overflow: TextOverflow.ellipsis)
                  : null,
              trailing: _soundUri != null
                  ? const Icon(Icons.check_rounded)
                  : const Icon(Icons.folder_open_rounded),
              onTap: () async {
                final picked = await OrbitNative.pickAudioFile();
                if (picked != null && mounted) {
                  setState(() {
                    _sound = picked.name;
                    _soundUri = picked.uri;
                  });
                  _startPreview(picked.uri);
                  if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _save() {
    HapticFeedback.mediumImpact();
    OrbitNative.stopSound();
    final existing = widget.existing;
    Navigator.pop(
      context,
      AlarmItem(
        id: existing?.id ?? DateTime.now().millisecondsSinceEpoch % 200000000,
        hour: _time.hour,
        minute: _time.minute,
        label: _label.text.trim().isEmpty ? 'Alarm' : _label.text.trim(),
        days: _days,
        enabled: _enabled,
        snoozeMinutes: _snoozeMinutes,
        sound: _sound,
        soundUri: _soundUri,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    const dayNamesId = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    const dayNamesEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final dayNames = _isId ? dayNamesId : dayNamesEn;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  widget.existing == null
                      ? widget.language.newAlarm
                      : widget.language.editAlarm,
                  style: theme.textTheme.headlineMedium,
                ),
                const Spacer(),
                const OrbitToy(
                  kind: ToyKind.star,
                  size: 54,
                  label: 'Bintang kuning',
                  color: _yellow,
                  secondary: _coral,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: _pickTime,
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.onSurface,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 8,
                  ),
                ),
                child: Text(
                  '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}',
                  style: theme.textTheme.displayLarge?.copyWith(fontSize: 76),
                ),
              ),
            ),
            Center(
              child: Text(
                _isId ? 'Ketuk jam untuk mengubahnya' : 'Tap time to change',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            const SizedBox(height: 22),
            TextField(
              controller: _label,
              maxLength: 20,
              inputFormatters: [LengthLimitingTextInputFormatter(20)],
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: _isId ? 'Nama alarm' : 'Alarm name',
                hintText: _isId
                    ? 'Bangun, kuliah, olahraga'
                    : 'Wake up, class, workout',
                counterText: '',
              ),
            ),
            const SizedBox(height: 22),
            Text(
              _isId ? 'Ulangi' : 'Repeat',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var day = 1; day <= 7; day++)
                  FilterChip(
                    label: Text(dayNames[day - 1]),
                    selected: _days.contains(day),
                    showCheckmark: false,
                    selectedColor: _lime,
                    labelStyle: TextStyle(
                      color: _days.contains(day)
                          ? Colors.black
                          : theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (selected) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        selected ? _days.add(day) : _days.remove(day);
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _days.isEmpty
                  ? (_isId
                        ? 'Tanpa hari berarti alarm berbunyi sekali.'
                        : 'No days selected means the alarm rings once.')
                  : (_isId
                        ? 'Alarm berbunyi pada hari yang dipilih.'
                        : 'Alarm rings on selected days.'),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 22),
            Text(
              _isId ? 'Tunda' : 'Snooze',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final minutes in [5, 10, 15])
                  ChoiceChip(
                    label: Text('$minutes ${widget.language.minutes}'),
                    selected: _snoozeMinutes == minutes,
                    showCheckmark: false,
                    selectedColor: _cyan,
                    labelStyle: TextStyle(
                      color: _snoozeMinutes == minutes
                          ? Colors.black
                          : theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() => _snoozeMinutes = minutes);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 22),
            InkWell(
              onTap: _openSoundPicker,
              borderRadius: BorderRadius.circular(18),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    AnimatedBuilder(
                      animation: _waveCtrl,
                      builder: (context, child) {
                        final s = _previewing && !reduced
                            ? 1.0 + _waveCtrl.value * 0.14
                            : 1.0;
                        return Transform.scale(scale: s, child: child);
                      },
                      child: SvgPicture.asset(
                        'assets/svg/icon-suara-gradient.svg',
                        width: 44,
                        height: 44,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.language.alarmSound,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        _sound,
                        style: theme.textTheme.bodyLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.language.alarmActive,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                SquishySwitch(
                  value: _enabled,
                  onChanged: (value) => setState(() => _enabled = value),
                ),
              ],
            ),
            const SizedBox(height: 24),
            SquishyButton(
              label: widget.language.saveAlarm,
              icon: Icons.check_rounded,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

class SquishyButton extends StatefulWidget {
  const SquishyButton({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.textColor,
    required this.onPressed,
    this.filled = true,
    this.compact = false,
  });

  final String label;
  final IconData? icon;
  final Color? color;
  final Color? textColor;
  final VoidCallback onPressed;
  final bool filled;
  final bool compact;

  @override
  State<SquishyButton> createState() => _SquishyButtonState();
}

class _SquishyButtonState extends State<SquishyButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background =
        widget.color ??
        (widget.filled
            ? (dark ? Colors.white : Colors.black)
            : Theme.of(context).colorScheme.surface);
    final foreground =
        widget.textColor ??
        (widget.filled
            ? (dark ? Colors.black : Colors.white)
            : (dark ? Colors.white : Colors.black));
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed && !reduced ? 0.93 : 1,
        duration: const Duration(milliseconds: 260),
        curve: Curves.elasticOut,
        child: SizedBox(
          width: widget.compact ? null : double.infinity,
          height: 58,
          child: widget.icon == null
              ? FilledButton(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    widget.onPressed();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: background,
                    foregroundColor: foreground,
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: Text(widget.label),
                )
              : FilledButton.icon(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    widget.onPressed();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: background,
                    foregroundColor: foreground,
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  icon: Icon(widget.icon),
                  label: Text(widget.label),
                ),
        ),
      ),
    );
  }
}

class SquishySwitch extends StatelessWidget {
  const SquishySwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      toggled: value,
      button: true,
      label: value ? 'Alarm aktif' : 'Alarm mati',
      onTap: () => onChanged(!value),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(!value);
        },
        child: SizedBox(
          width: 68,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: Duration(milliseconds: reduced ? 80 : 320),
              curve: Curves.elasticOut,
              width: 62,
              height: 36,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: value
                    ? _lime
                    : (dark
                          ? const Color(0xFF333333)
                          : const Color(0xFFD8D8D2)),
                borderRadius: BorderRadius.circular(999),
              ),
              child: AnimatedAlign(
                duration: Duration(milliseconds: reduced ? 80 : 360),
                curve: Curves.elasticOut,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: value ? Colors.black : Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    value ? Icons.alarm_rounded : Icons.alarm_off_rounded,
                    size: 16,
                    color: value ? _lime : Colors.black54,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
