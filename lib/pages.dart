import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'alarm_notifications.dart';
import 'orbit_native.dart';
import 'timers_controller.dart';
import 'toys.dart';

const coral = Color(0xFFFF5A4E);
const cyan = Color(0xFF35C4DC);
const lime = Color(0xFFB7F04A);
const yellow = Color(0xFFFFC94D);
const violet = Color(0xFF9B7BFF);
const orange = Color(0xFFFF8A3D);
const toyColors = [coral, cyan, lime, yellow, violet];

enum OrbitPage { alarm, stopwatch, timer, settings }

enum AppLanguage { id, en }

extension LangText on AppLanguage {
  bool get isId => this == AppLanguage.id;
  String get alarm => 'Alarm';
  String get stopwatch => 'Stopwatch';
  String get timer => 'Timer';
  String get settings => isId ? 'Pengaturan' : 'Settings';
  String get language => isId ? 'Bahasa' : 'Language';
  String get appearance => isId ? 'Tampilan' : 'Appearance';
  String get dark => isId ? 'Gelap' : 'Dark';
  String get light => isId ? 'Terang' : 'Light';
  String get system => isId ? 'Sistem' : 'System';
  String get start => isId ? 'Mulai' : 'Start';
  String get pause => isId ? 'Jeda' : 'Pause';
  String get resume => isId ? 'Lanjut' : 'Resume';
  String get reset => isId ? 'Ulang' : 'Reset';
  String get done => isId ? 'Selesai' : 'Done';
  String get lap => 'Flag';
  String get minutes => isId ? 'menit' : 'minutes';
  String get menuHint => isId ? 'Seret dan Guncang' : 'Drag and Shake';
  String get yourAlarms => isId ? 'Alarm kamu' : 'Your alarms';
  String get newAlarm => isId ? 'Alarm baru' : 'New alarm';
  String get editAlarm => isId ? 'Ubah alarm' : 'Edit alarm';
  String get saveAlarm => isId ? 'Simpan alarm' : 'Save alarm';
  String get alarmSound => isId ? 'Suara alarm' : 'Alarm sound';
  String get alarmActive => isId ? 'Alarm aktif' : 'Alarm active';
  String get wakeUp => isId ? 'Saat nya bangun' : 'Time to wake up';
  String get dismissAlarm => isId ? 'Matikan alarm' : 'Turn off alarm';
  String snoozeLabel(int m) => isId ? 'Tunda $m menit' : 'Snooze $m min';
}

/// Squishy pill button shared by Stopwatch, Timer, Settings, and Ringing.
class SquishyPill extends StatefulWidget {
  const SquishyPill({
    super.key,
    required this.label,
    required this.color,
    required this.onPressed,
    this.icon,
    this.leading,
    this.big = false,
    this.circle = false,
    this.textColor,
  });

  final String label;
  final Color color;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Widget? leading;
  final bool big;
  final bool circle;
  final Color? textColor;

  @override
  State<SquishyPill> createState() => _SquishyPillState();
}

class _SquishyPillState extends State<SquishyPill> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final sx = _pressed && !reduced ? (widget.circle ? 1.08 : 1.04) : 1.0;
    final sy = _pressed && !reduced ? 0.90 : 1.0;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled
            ? (_) {
                setState(() => _pressed = false);
                HapticFeedback.lightImpact();
                widget.onPressed!();
              }
            : null,
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed && reduced ? 0.96 : 1.0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.elasticOut,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: _pressed && !reduced ? 1.0 : 0.0),
            duration: Duration(milliseconds: reduced ? 60 : 240),
            curve: Curves.elasticOut,
            builder: (context, v, child) => Transform(
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(
                1 + (sx - 1) * v,
                1 + (sy - 1) * v,
                1,
              ),
              child: child,
            ),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: widget.circle ? 96 : null,
              height: widget.circle ? 96 : null,
              padding: EdgeInsets.only(bottom: _pressed ? 2 : 6),
              decoration: BoxDecoration(
                color: Color.lerp(widget.color, Colors.black, 0.36)!
                    .withValues(alpha: enabled ? 1.0 : 0.35),
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: Color.lerp(widget.color, Colors.black, 0.35)!
                        .withValues(alpha: _pressed ? 0.22 : 0.42),
                    blurRadius: _pressed ? 8 : 16,
                    offset: Offset(0, _pressed ? 3 : 8),
                  ),
                  BoxShadow(
                    color: widget.color.withValues(
                      alpha: _pressed ? 0.18 : 0.35,
                    ),
                    blurRadius: _pressed ? 10 : 20,
                    offset: Offset(0, _pressed ? 4 : 10),
                  ),
                ],
              ),
              child: Container(
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(
                  horizontal: widget.circle ? 8 : (widget.big ? 34 : 22),
                  vertical: widget.circle ? 6 : (widget.big ? 17 : 12),
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.lerp(widget.color, Colors.white, 0.26)!.withValues(
                        alpha: enabled ? 1.0 : 0.35,
                      ),
                      enabled
                          ? widget.color
                          : widget.color.withValues(alpha: 0.35),
                      Color.lerp(widget.color, Colors.black, 0.12)!.withValues(
                        alpha: enabled ? 1.0 : 0.35,
                      ),
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: enabled ? 0.32 : 0.12),
                    width: 1.2,
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.leading != null) ...[
                        widget.leading!,
                        const SizedBox(width: 8),
                      ],
                      if (widget.icon != null) ...[
                        Icon(
                          widget.icon,
                          color: const Color(0xFF111111),
                          size: widget.big ? 28 : 22,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        widget.label,
                        style: TextStyle(
                          color: widget.textColor ?? const Color(0xFF111111),
                          fontSize: widget.big ? 21 : 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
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

class OrbitHeader extends StatelessWidget {
  const OrbitHeader({
    super.key,
    required this.onMenu,
    this.title,
    this.toy,
    this.trailing,
  });
  final VoidCallback onMenu;
  final String? title;
  final Widget? toy;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    return Row(
      children: [
        Semantics(
          button: true,
          label: 'Menu',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              onMenu();
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 2,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final w in [22.0, 16.0, 11.0]) ...[
                          Container(
                            width: w,
                            height: 3,
                            decoration: BoxDecoration(
                              color: ink,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          if (w != 11) const SizedBox(height: 5),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'ORBIT',
                    style: TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -.5,
                      color: ink,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(
                      color: coral,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (title case final t?) ...[
          const SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(t, maxLines: 1, style: theme.textTheme.titleLarge),
              ),
            ),
          ),
        ] else
          const Spacer(),
        if (toy case final t?) ...[const SizedBox(width: 8), t],
        ?trailing,
      ],
    );
  }
}

class FlagBadge extends StatelessWidget {
  const FlagBadge({super.key, required this.uk});
  final bool uk;
  @override
  Widget build(BuildContext context) => ClipOval(
    child: SvgPicture.asset(
      uk ? 'assets/svg/bendera-uk.svg' : 'assets/svg/bendera-indonesia.svg',
      width: 28,
      height: 28,
    ),
  );
}

/// Sidebar 70% opened by burger or ORBIT title.
class OrbitDrawer extends StatelessWidget {
  const OrbitDrawer({
    super.key,
    required this.page,
    required this.language,
    required this.onSelect,
  });

  final OrbitPage page;
  final AppLanguage language;
  final ValueChanged<OrbitPage> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final items = <(OrbitPage, String, ToyKind, Color, Color)>[
      (OrbitPage.alarm, language.alarm, ToyKind.planet, coral, lime),
      (OrbitPage.stopwatch, language.stopwatch, ToyKind.orb, cyan, lime),
      (OrbitPage.timer, language.timer, ToyKind.star, yellow, coral),
      (OrbitPage.settings, language.settings, ToyKind.torus, violet, cyan),
    ];
    return Drawer(
      width: MediaQuery.sizeOf(context).width * 0.70,
      backgroundColor: dark ? const Color(0xFF0B0B0D) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(34)),
      ),
      child: SafeArea(
        child: Stack(
          children: [
            const Positioned.fill(child: OrbitFireworks()),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'ORBIT',
                        style: TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        width: 9,
                        height: 9,
                        decoration: const BoxDecoration(
                          color: coral,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        decoration: BoxDecoration(
                          color: dark
                              ? const Color(0xFF1A1A1E)
                              : const Color(0xFFEBEBE6),
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          onPressed: () => Navigator.maybePop(context),
                          icon: const Icon(Icons.close_rounded),
                          tooltip: language.isId ? 'Tutup' : 'Close',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 42),
                  for (final (itemPage, label, kind, color, secondary)
                      in items) ...[
                    _DrawerItem(
                      label: label,
                      kind: kind,
                      color: color,
                      secondary: secondary,
                      selected: page == itemPage,
                      onTap: () => onSelect(itemPage),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const Spacer(),
                  Row(
                    children: [
                      const OrbitToy(
                        kind: ToyKind.capsule,
                        size: 64,
                        label: 'Kapsul',
                        color: lime,
                        secondary: violet,
                      ),
                      const SizedBox(width: 6),
                      const OrbitToy(
                        kind: ToyKind.blob,
                        size: 52,
                        label: 'Blob',
                        color: coral,
                        secondary: yellow,
                      ),
                      const Spacer(),
                      Text('v1.0.0', style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem extends StatefulWidget {
  const _DrawerItem({
    required this.label,
    required this.kind,
    required this.color,
    required this.secondary,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final ToyKind kind;
  final Color color;
  final Color secondary;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_DrawerItem> createState() => _DrawerItemState();
}

class _DrawerItemState extends State<_DrawerItem> {
  bool _pressed = false;
  int _toyJump = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() {
          _pressed = false;
          _toyJump++;
        });
        HapticFeedback.selectionClick();
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: _pressed ? 1.0 : 0.0),
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutBack,
        builder: (context, v, child) => Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(1 + 0.05 * v, 1 - 0.08 * v, 1),
          child: child,
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: widget.selected
                ? widget.color
                : (dark ? const Color(0xFF171717) : const Color(0xFFF4F4F1)),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: .35),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
            border: Border(
              bottom: BorderSide(
                color: widget.color.withValues(alpha: .6),
                width: 4,
              ),
            ),
          ),
          child: Row(
            children: [
              IgnorePointer(
                child: OrbitToy(
                  kind: widget.kind,
                  size: 52,
                  label: widget.label,
                  color: widget.color,
                  secondary: widget.secondary,
                  jumpSignal: _toyJump,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: widget.selected
                        ? const Color(0xFF111111)
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ),
              if (widget.selected)
                const Icon(
                  Icons.arrow_forward_rounded,
                  color: Color(0xFF111111),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _fmt(Duration d, {bool centis = false}) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  final s = d.inSeconds % 60;
  final base =
      '${h > 0 ? '$h:' : ''}${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  if (!centis) return base;
  final cs = (d.inMilliseconds % 1000) ~/ 10;
  return '$base.${cs.toString().padLeft(2, '0')}';
}

/// Stopwatch: diagonal race-track layout, laps as colorful ribbons filling
/// the lower half, giant squishy controls anchored at the bottom.
class StopwatchPage extends StatefulWidget {
  const StopwatchPage({
    super.key,
    required this.language,
    required this.onMenu,
    required this.controller,
    this.trailing,
    this.notifications,
  });

  final AppLanguage language;
  final VoidCallback onMenu;
  final OrbitStopwatchController controller;
  final Widget? trailing;
  final AlarmNotifications? notifications;

  @override
  State<StopwatchPage> createState() => _StopwatchPageState();
}

class _StopwatchPageState extends State<StopwatchPage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  int _burst = 0;
  OrbitBurst? _burstEvent;
  int _toyJump = 0;
  int _starJump = 0;
  int _capsuleBlink = 0;
  int _lastTenSec = 0;
  int _lastTenth = 0;
  double _starPhase = 0;
  double _trackPhase = 0;
  bool _cardPressed = false;
  int _digitBounce = 0;
  final _neighborSignal = ValueNotifier<int>(0);

  bool get _running => widget.controller.running;
  Duration get _elapsed => widget.controller.elapsed;
  List<Duration> get _laps => widget.controller.laps;

  @override
  void initState() {
    super.initState();
    _lastTenSec = _elapsed.inSeconds ~/ 10;
    _ticker = createTicker((_) {
      if (_running) {
        final next = _elapsed;
        final tenSec = next.inSeconds ~/ 10;
        final tenth = next.inMilliseconds ~/ 120;
        final speedBoost = (1.0 + next.inSeconds / 25.0).clamp(1.0, 3.2);
        setState(() {
          _trackPhase = (_trackPhase + 0.018 * speedBoost) % 1.0;
          _starPhase = (_starPhase + 0.032 * speedBoost) % (math.pi * 2);
          if (tenSec > _lastTenSec) {
            _lastTenSec = tenSec;
            _burstEvent = OrbitBurst(
              id: ++_burst,
              originFraction: const Offset(0.5, 0.25),
            );
          }
          if (tenth != _lastTenth) {
            _lastTenth = tenth;
            _capsuleBlink++;
          }
        });
      }
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _neighborSignal.dispose();
    super.dispose();
  }

  void _spawnSparkle(Color color, [Offset? frac]) {
    setState(() {
      _burstEvent = OrbitBurst(
        id: ++_burst,
        color: color,
        originFraction: frac,
      );
    });
  }

  void _toggle() {
    HapticFeedback.mediumImpact();
    final wasRunning = _running;
    widget.controller.toggle(
      notifications: widget.notifications,
      isId: widget.language.isId,
    );
    if (!wasRunning) {
      setState(() => _burst++);
    }
  }

  void _lap() {
    if (!_running) return;
    HapticFeedback.lightImpact();
    final snap = _elapsed;
    widget.controller.addLap(
      notifications: widget.notifications,
      isId: widget.language.isId,
      formattedTime: _fmt(snap, centis: true),
    );
    setState(() {
      _starJump++;
      _burstEvent = OrbitBurst(
        id: ++_burst,
        color: yellow,
        originFraction: const Offset(0.84, 0.44),
      );
    });
  }

  void _reset() {
    HapticFeedback.mediumImpact();
    widget.controller.reset();
    setState(() {
      _lastTenSec = 0;
      _lastTenth = 0;
      _starPhase = 0;
      _toyJump++;
      _starJump++;
      _digitBounce++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lang = widget.language;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final elapsed = _elapsed;
        final laps = _laps;
        final running = _running;
        final secondsProgress = (elapsed.inMilliseconds % 60000) / 60000;
        final starRunX = running && !reduced
            ? math.sin(_starPhase) * 14.0
            : 0.0;
        final starRunY = running && !reduced
            ? math.cos(_starPhase * 2) * 5.0
            : 0.0;

        return Stack(
          children: [
            Positioned.fill(
              child: OrbitFireworks(
                burstSignal: _burst,
                burstEvent: _burstEvent,
              ),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _DiagonalRibbons(
                  phase: _trackPhase,
                  running: running && !reduced,
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _PageHeader(
                      title: null,
                      onMenu: widget.onMenu,
                      trailing: widget.trailing,
                      toy: OrbitToy(
                        kind: ToyKind.orb,
                        size: 64,
                        label: 'Bulan stopwatch',
                        color: cyan,
                        secondary: lime,
                        jumpSignal: _toyJump,
                        neighborSignal: _neighborSignal,
                        onSparkle: (c) =>
                            _spawnSparkle(c, const Offset(0.85, 0.1)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTapDown: (_) => setState(() => _cardPressed = true),
                      onTapUp: (_) {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _cardPressed = false;
                          _digitBounce++;
                        });
                      },
                      onTapCancel: () => setState(() => _cardPressed = false),
                      child: AnimatedScale(
                        scale: _cardPressed && !reduced ? 0.97 : 1.0,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.elasticOut,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(34),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              TweenAnimationBuilder<double>(
                                key: ValueKey(_digitBounce),
                                tween: Tween(begin: 1.06, end: 1.0),
                                duration: const Duration(milliseconds: 260),
                                curve: Curves.elasticOut,
                                builder: (context, s, child) => Transform.scale(
                                  scale: reduced ? 1.0 : s,
                                  child: child,
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.center,
                                  child: Text(
                                    _fmt(elapsed, centis: true),
                                    style: theme.textTheme.displayLarge
                                        ?.copyWith(fontSize: 76),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: secondsProgress,
                                  minHeight: 14,
                                  backgroundColor:
                                      theme.brightness == Brightness.dark
                                      ? const Color(0xFF262626)
                                      : const Color(0xFFE7E7E0),
                                  valueColor: const AlwaysStoppedAnimation(
                                    cyan,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        OrbitToy(
                          kind: ToyKind.capsule,
                          size: 76,
                          label: 'Kapsul balap',
                          color: lime,
                          secondary: violet,
                          splitOnTap: true,
                          jumpSignal: _toyJump,
                          blinkSignal: _capsuleBlink,
                          neighborSignal: _neighborSignal,
                          onSparkle: (c) =>
                              _spawnSparkle(c, const Offset(0.14, 0.44)),
                        ),
                        Transform.translate(
                          offset: Offset(starRunX, starRunY),
                          child: OrbitToy(
                            kind: ToyKind.star,
                            size: 62,
                            label: 'Bintang finish',
                            color: yellow,
                            secondary: coral,
                            jumpSignal: _starJump,
                            neighborSignal: _neighborSignal,
                            onSparkle: (c) =>
                                _spawnSparkle(c, const Offset(0.86, 0.44)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 176,
                      child: laps.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  OrbitToy(
                                    kind: ToyKind.blob,
                                    size: 92,
                                    label: 'Blob menunggu',
                                    color: coral,
                                    secondary: yellow,
                                    jumpSignal: _toyJump,
                                    neighborSignal: _neighborSignal,
                                    onSparkle: (c) => _spawnSparkle(
                                      c,
                                      const Offset(0.5, 0.62),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    lang.isId
                                        ? 'Belum ada Flag'
                                        : 'No flags yet',
                                    style: theme.textTheme.titleLarge,
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              physics: const BouncingScrollPhysics(),
                              itemCount: laps.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, i) {
                                final lap = laps[i];
                                final prev = i + 1 < laps.length
                                    ? laps[i + 1]
                                    : Duration.zero;
                                final split = lap - prev;
                                final color = toyColors[i % toyColors.length];
                                return Container(
                                  height: 52,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                  ),
                                  decoration: BoxDecoration(
                                    color: color,
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          '${lang.lap} ${laps.length - i}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Color(0xFF111111),
                                            fontWeight: FontWeight.w800,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerRight,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                '+${_fmt(split, centis: true)}',
                                                style: const TextStyle(
                                                  color: Color(0xFF111111),
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Text(
                                                _fmt(lap, centis: true),
                                                style: const TextStyle(
                                                  color: Color(0xFF111111),
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 18,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                    const Spacer(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        OrbitToy(
                          kind: ToyKind.torus,
                          size: 72,
                          label: 'Cincin stopwatch',
                          color: violet,
                          secondary: cyan,
                          jumpSignal: _toyJump,
                          neighborSignal: _neighborSignal,
                          onSparkle: (c) =>
                              _spawnSparkle(c, const Offset(0.16, 0.72)),
                        ),
                        OrbitToy(
                          kind: ToyKind.planet,
                          size: 96,
                          label: 'Planet stopwatch',
                          jumpSignal: _toyJump,
                          neighborSignal: _neighborSignal,
                          onSparkle: (c) =>
                              _spawnSparkle(c, const Offset(0.5, 0.72)),
                        ),
                        OrbitToy(
                          kind: ToyKind.blob,
                          size: 68,
                          label: 'Blob stopwatch',
                          color: coral,
                          secondary: yellow,
                          jumpSignal: _toyJump,
                          neighborSignal: _neighborSignal,
                          onSparkle: (c) =>
                              _spawnSparkle(c, const Offset(0.84, 0.72)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: SquishyPill(
                            label: lang.reset,
                            color: violet,
                            textColor: Colors.white,
                            onPressed:
                                elapsed == Duration.zero && laps.isEmpty
                                    ? null
                                    : _reset,
                          ),
                        ),
                        const SizedBox(width: 12),
                        SquishyPill(
                          label: running
                              ? lang.pause
                              : (elapsed == Duration.zero
                                    ? lang.start
                                    : lang.resume),
                          color: lime,
                          big: true,
                          circle: true,
                          onPressed: _toggle,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SquishyPill(
                            label: lang.lap,
                            color: orange,
                            textColor: Colors.white,
                            onPressed: running ? _lap : null,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DiagonalRibbons extends CustomPainter {
  const _DiagonalRibbons({required this.phase, required this.running});

  final double phase;
  final bool running;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = [cyan, lime, yellow, coral, violet];
    for (var i = 0; i < colors.length; i++) {
      final y = size.height * (0.52 + i * 0.11);
      final path = Path()
        ..moveTo(-40, y + 60)
        ..quadraticBezierTo(size.width * 0.5, y - 70, size.width + 40, y + 30)
        ..lineTo(size.width + 40, y + 62)
        ..quadraticBezierTo(size.width * 0.5, y - 38, -40, y + 92)
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = colors[i].withValues(alpha: running ? 0.13 : 0.10),
      );
      if (running) {
        final t = (phase + i * 0.2) % 1.0;
        final x = -20 + t * (size.width + 40);
        final py = y + 30 - math.sin(t * math.pi) * 65;
        canvas.drawCircle(
          Offset(x, py),
          14,
          Paint()
            ..color = colors[i].withValues(alpha: 0.42)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DiagonalRibbons oldDelegate) =>
      running != oldDelegate.running ||
      (running && phase != oldDelegate.phase);
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({
    this.title,
    required this.onMenu,
    required this.toy,
    this.trailing,
  });
  final String? title;
  final VoidCallback onMenu;
  final Widget toy;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) =>
      OrbitHeader(onMenu: onMenu, title: title, toy: toy, trailing: trailing);
}

/// Timer: giant ring dial in the middle, 3 preset bubbles alternating with
/// 5 interactive decor toys orbiting it, control deck at the bottom.
class TimerPage extends StatefulWidget {
  const TimerPage({
    super.key,
    required this.language,
    required this.onMenu,
    required this.controller,
    this.trailing,
  });

  final AppLanguage language;
  final VoidCallback onMenu;
  final OrbitTimerController controller;
  final Widget? trailing;

  @override
  State<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends State<TimerPage> with TickerProviderStateMixin {
  late final AnimationController _orbitCtrl;
  late final AnimationController _pulseCtrl;
  int _burst = 0;
  OrbitBurst? _burstEvent;
  int _planetJump = 0;
  int _allJump = 0;
  int _confettiSignal = 0;
  int _digitBounce = 0;
  bool _minusPressed = false;
  bool _plusPressed = false;
  int _lastSeenFinish = 0;
  final _neighborSignal = ValueNotifier<int>(0);

  Duration get _total => widget.controller.total;
  Duration get _left => widget.controller.left;
  bool get _running => widget.controller.running;
  bool get _completed => widget.controller.completed;

  @override
  void initState() {
    super.initState();
    _orbitCtrl = AnimationController(
      vsync: this,
      duration: Duration(seconds: _running ? 12 : 26),
    );
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _lastSeenFinish = widget.controller.finishSignal;
    widget.controller.addListener(_onControllerChanged);
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final targetDuration = Duration(seconds: _running ? 12 : 26);
    if (_orbitCtrl.duration != targetDuration) {
      _orbitCtrl.duration = targetDuration;
      if (!MediaQuery.disableAnimationsOf(context)) _orbitCtrl.repeat();
    }
    if (widget.controller.finishSignal != _lastSeenFinish) {
      _lastSeenFinish = widget.controller.finishSignal;
      setState(() {
        _allJump++;
        _planetJump++;
        _confettiSignal++;
        _burstEvent = OrbitBurst(
          id: ++_burst,
          color: coral,
          originFraction: const Offset(0.5, 0.42),
          big: true,
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.language.isId ? 'Timer selesai' : 'Timer done'),
        ),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _orbitCtrl.stop();
    } else if (!_orbitCtrl.isAnimating) {
      _orbitCtrl.repeat();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _orbitCtrl.dispose();
    _pulseCtrl.dispose();
    _neighborSignal.dispose();
    super.dispose();
  }

  void _setMinutes(int minutes) {
    HapticFeedback.selectionClick();
    widget.controller.setMinutes(minutes);
    setState(() {
      _planetJump++;
      _digitBounce++;
      _burstEvent = OrbitBurst(
        id: ++_burst,
        color: coral,
        originFraction: const Offset(0.5, 0.42),
      );
    });
  }

  void _toggle() {
    HapticFeedback.mediumImpact();
    final wasRunning = _running;
    final wasCompleted = _completed;
    widget.controller.toggle();
    if (!wasRunning && !wasCompleted) {
      setState(() => _burst++);
    } else if (wasCompleted) {
      _resetOrbitAnim();
    }
  }

  void _resetOrbitAnim() {
    _orbitCtrl.duration = const Duration(seconds: 26);
    _orbitCtrl
        .animateBack(
          0,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutBack,
        )
        .whenComplete(() {
          if (mounted && !MediaQuery.disableAnimationsOf(context)) {
            _orbitCtrl.repeat();
          }
        });
  }

  void _reset() {
    HapticFeedback.lightImpact();
    widget.controller.reset();
    _resetOrbitAnim();
    setState(() => _digitBounce++);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lang = widget.language;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final presets = [1, 5, 10];
    final presetColors = [coral, cyan, lime];
    final decor = [
      (-math.pi / 6, ToyKind.star, yellow, coral, 'assets/svg/bintang-timer.svg'),
      (math.pi * 0.39, ToyKind.blob, violet, cyan, 'assets/svg/blob-violet-timer.svg'),
      (math.pi * 0.61, ToyKind.orb, yellow, cyan, 'assets/svg/bulan-kuning-timer.svg'),
      (math.pi * 1.08, ToyKind.orb, cyan, lime, 'assets/svg/orb-cyan-timer.svg'),
      (math.pi * 1.28, ToyKind.torus, coral, violet, 'assets/svg/torus-pink-timer.svg'),
    ];

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final total = _total;
        final left = _left;
        final running = _running;
        final completed = _completed;
        final activeDecorIdx = widget.controller.activeDecorIdx;
        final remainingFrac = total.inMilliseconds == 0
            ? 0.0
            : (left.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
        final elapsedFrac = 1.0 - remainingFrac;
        final lastTen = running && left.inSeconds <= 10 && left > Duration.zero;

        return Stack(
          children: [
            Positioned.fill(
              child: OrbitFireworks(
                burstSignal: _burst,
                burstEvent: _burstEvent,
              ),
            ),
            Positioned.fill(child: OrbitConfetti(signal: _confettiSignal)),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                child: Column(
                  children: [
                    _PageHeader(
                      title: null,
                      onMenu: widget.onMenu,
                      trailing: widget.trailing,
                      toy: OrbitToy(
                        kind: ToyKind.star,
                        size: 64,
                        label: 'Bintang timer',
                        color: yellow,
                        secondary: coral,
                        jumpSignal: _allJump,
                        neighborSignal: _neighborSignal,
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final side = math.min(
                            constraints.maxWidth,
                            constraints.maxHeight,
                          );
                          return Center(
                            child: SizedBox(
                              width: side,
                              height: side,
                              child: AnimatedBuilder(
                                animation: Listenable.merge([
                                  _orbitCtrl,
                                  _pulseCtrl,
                                ]),
                                builder: (context, _) {
                                  final orbitAngle = reduced
                                      ? 0.0
                                      : _orbitCtrl.value * math.pi * 2;
                                  final pulse = reduced
                                      ? 1.0
                                      : (1.0 + _pulseCtrl.value * 0.06);
                                  final digitPulse = lastTen && !reduced
                                      ? 1.0 + _pulseCtrl.value * 0.12
                                      : 1.0;

                                  return Stack(
                                    clipBehavior: Clip.none,
                                    alignment: Alignment.center,
                                    children: [
                                      CustomPaint(
                                        size: Size(side * 0.72, side * 0.72),
                                        painter: _TimerOrbitPainter(
                                          progress: remainingFrac,
                                          dashPhase: orbitAngle,
                                          running: running && !reduced,
                                          dark:
                                              theme.brightness ==
                                              Brightness.dark,
                                        ),
                                      ),
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          OrbitToy(
                                            kind: ToyKind.planet,
                                            size: 100,
                                            label: 'Planet timer',
                                            jumpSignal: _planetJump,
                                            shakeScale: 0.36,
                                            maxDrag: 44,
                                            spinSpeed: running
                                                ? 1.4 + elapsedFrac * 3.2
                                                : 1.0,
                                            agitation: running
                                                ? (elapsedFrac * 0.85)
                                                : 0.0,
                                            neighborSignal: _neighborSignal,
                                            onSparkle: (c) => setState(() {
                                              _burstEvent = OrbitBurst(
                                                id: ++_burst,
                                                color: c,
                                                originFraction: const Offset(
                                                  0.5,
                                                  0.42,
                                                ),
                                              );
                                            }),
                                          ),
                                          TweenAnimationBuilder<double>(
                                            key: ValueKey(_digitBounce),
                                            tween: Tween(begin: 1.08, end: 1.0),
                                            duration: const Duration(
                                              milliseconds: 240,
                                            ),
                                            curve: Curves.elasticOut,
                                            builder: (context, s, child) =>
                                                Transform.scale(
                                                  scale:
                                                      (reduced ? 1.0 : s) *
                                                      digitPulse,
                                                  child: child,
                                                ),
                                            child: Text(
                                              _fmt(left),
                                              style: theme
                                                  .textTheme
                                                  .displayLarge
                                                  ?.copyWith(
                                                    fontSize: 60,
                                                    color: lastTen
                                                        ? coral
                                                        : null,
                                                  ),
                                            ),
                                          ),
                                          Text(
                                            '${total.inMinutes} ${lang.minutes}',
                                            style: theme.textTheme.bodyMedium,
                                          ),
                                        ],
                                      ),
                                      for (var i = 0; i < presets.length; i++)
                                        Positioned(
                                          left:
                                              side / 2 +
                                              math.cos(
                                                    -math.pi / 2 +
                                                        i *
                                                            (math.pi *
                                                                2 /
                                                                presets
                                                                    .length) +
                                                        orbitAngle,
                                                  ) *
                                                  side *
                                                  0.375 -
                                              34,
                                          top:
                                              side / 2 +
                                              math.sin(
                                                    -math.pi / 2 +
                                                        i *
                                                            (math.pi *
                                                                2 /
                                                                presets
                                                                    .length) +
                                                        orbitAngle,
                                                  ) *
                                                  side *
                                                  0.375 -
                                              34,
                                          child: Transform.scale(
                                            scale: total.inMinutes == presets[i]
                                                ? pulse
                                                : 1.0,
                                            child: _PresetBubble(
                                              minutes: presets[i],
                                              color: presetColors[i],
                                              selected:
                                                  total.inMinutes == presets[i],
                                              onTap: () =>
                                                  _setMinutes(presets[i]),
                                            ),
                                          ),
                                        ),
                                      for (var i = 0; i < decor.length; i++)
                                        Positioned(
                                          left:
                                              side / 2 +
                                              math.cos(
                                                    decor[i].$1 + orbitAngle,
                                                  ) *
                                                  side *
                                                  0.375 -
                                              26,
                                          top:
                                              side / 2 +
                                              math.sin(
                                                    decor[i].$1 + orbitAngle,
                                                  ) *
                                                  side *
                                                  0.375 -
                                              26,
                                          child: OrbitToy(
                                            kind: decor[i].$2,
                                            asset: decor[i].$5,
                                            size: 52,
                                            label: 'Dekor timer $i',
                                            color: decor[i].$3,
                                            secondary: decor[i].$4,
                                            jumpSignal: _allJump,
                                            shakeScale: 0.36,
                                            maxDrag: 44,
                                            highlight:
                                                running && activeDecorIdx == i,
                                            neighborSignal: _neighborSignal,
                                            onSparkle: (c) => setState(() {
                                              _burstEvent = OrbitBurst(
                                                id: ++_burst,
                                                color: c,
                                                originFraction: Offset(
                                                  0.5 +
                                                      math.cos(
                                                            decor[i].$1 +
                                                                orbitAngle,
                                                          ) *
                                                          0.32,
                                                  0.42 +
                                                      math.sin(
                                                            decor[i].$1 +
                                                                orbitAngle,
                                                          ) *
                                                          0.22,
                                                ),
                                              );
                                            }),
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    // Minute stepper deck.
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          GestureDetector(
                            onTapDown: (_) =>
                                setState(() => _minusPressed = true),
                            onTapUp: (_) =>
                                setState(() => _minusPressed = false),
                            onTapCancel: () =>
                                setState(() => _minusPressed = false),
                            child: AnimatedScale(
                              scale: _minusPressed && !reduced ? 0.85 : 1.0,
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.elasticOut,
                              child: IconButton.filledTonal(
                                onPressed: total.inMinutes > 1
                                    ? () => _setMinutes(total.inMinutes - 1)
                                    : null,
                                icon: const Icon(Icons.remove_rounded),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${total.inMinutes} ${lang.minutes}',
                                  maxLines: 1,
                                  style: theme.textTheme.titleLarge,
                                ),
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTapDown: (_) =>
                                setState(() => _plusPressed = true),
                            onTapUp: (_) =>
                                setState(() => _plusPressed = false),
                            onTapCancel: () =>
                                setState(() => _plusPressed = false),
                            child: AnimatedScale(
                              scale: _plusPressed && !reduced ? 0.85 : 1.0,
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.elasticOut,
                              child: IconButton.filledTonal(
                                onPressed: total.inMinutes < 180
                                    ? () => _setMinutes(total.inMinutes + 1)
                                    : null,
                                icon: const Icon(Icons.add_rounded),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: SquishyPill(
                            label: lang.reset,
                            color: cyan,
                            onPressed: _reset,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: SquishyPill(
                            label: completed
                                ? lang.done
                                : (running ? lang.pause : lang.start),
                            color: coral,
                            onPressed: _toggle,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TimerOrbitPainter extends CustomPainter {
  const _TimerOrbitPainter({
    required this.progress,
    required this.dashPhase,
    required this.running,
    required this.dark,
  });

  final double progress;
  final double dashPhase;
  final bool running;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 11;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Base dashed orbit track.
    final dashPaint = Paint()
      ..color = (dark ? Colors.white : Colors.black).withValues(
        alpha: running ? 0.22 : 0.13,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    const dashes = 28;
    const dashSweep = (math.pi * 2 / dashes) * 0.48;
    for (var i = 0; i < dashes; i++) {
      final start = (i / dashes) * math.pi * 2 + dashPhase;
      canvas.drawArc(rect, start, dashSweep, false, dashPaint);
    }

    // Track under progress arc.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = dark ? const Color(0xFF222222) : const Color(0xFFEDEDE6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8,
    );

    // Remaining time arc.
    if (progress > 0.002) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * progress.clamp(0.0, 1.0),
        false,
        Paint()
          ..color = coral
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_TimerOrbitPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      dashPhase != oldDelegate.dashPhase ||
      running != oldDelegate.running ||
      dark != oldDelegate.dark;
}

class _PresetBubble extends StatefulWidget {
  const _PresetBubble({
    required this.minutes,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final int minutes;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_PresetBubble> createState() => _PresetBubbleState();
}

class _PresetBubbleState extends State<_PresetBubble>
    with SingleTickerProviderStateMixin {
  bool _pressed = false;
  bool _dragging = false;
  Offset _offset = Offset.zero;
  Offset _velocity = Offset.zero;
  Duration? _lastTick;
  late final Ticker _ticker;
  int _lastSeenShakeId = 0;
  late final math.Random _rng;

  @override
  void initState() {
    super.initState();
    _rng = math.Random(widget.minutes * 31);
    _ticker = createTicker(_tick);
    _lastSeenShakeId = orbitShakeVector.value.id;
    orbitShakeVector.addListener(_onShake);
  }

  @override
  void dispose() {
    orbitShakeVector.removeListener(_onShake);
    _ticker.dispose();
    super.dispose();
  }

  void _onShake() {
    final sample = orbitShakeVector.value;
    if (!mounted || sample.id == _lastSeenShakeId) return;
    _lastSeenShakeId = sample.id;
    if (MediaQuery.disableAnimationsOf(context)) return;
    _velocity += Offset(
      (sample.dx * 11 + (_rng.nextDouble() - 0.5) * 32),
      (sample.dy * 11 + (_rng.nextDouble() - 0.5) * 32),
    );
    if (_velocity.distance > 340) {
      _velocity = _velocity / _velocity.distance * 340;
    }
    _startSpring();
  }

  void _startSpring() {
    _lastTick = null;
    if (!_ticker.isActive) _ticker.start();
  }

  void _tick(Duration elapsed) {
    final last = _lastTick;
    _lastTick = elapsed;
    if (last == null) return;
    final dt = math.min((elapsed - last).inMicroseconds / 1e6, 0.032);
    if (dt <= 0) return;
    final accel = -_offset * 110.0 - _velocity * 10.5;
    _velocity += accel * dt;
    _offset += _velocity * dt;
    if (!_dragging && _offset.distance > 42) {
      _offset = _offset / _offset.distance * 42;
      _velocity *= 0.6;
    }
    if (_offset.distance < 0.4 && _velocity.distance < 5) {
      _offset = Offset.zero;
      _velocity = Offset.zero;
      _ticker.stop();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      onPanStart: (_) {
        _ticker.stop();
        _velocity = Offset.zero;
        setState(() {
          _pressed = true;
          _dragging = true;
        });
        HapticFeedback.selectionClick();
      },
      onPanUpdate: (details) {
        setState(() {
          final next = _offset + details.delta;
          final d = next.distance;
          _offset = d <= 48 ? next : next / d * (48 + 16 * (1 - math.exp(-(d - 48) / 36)));
        });
      },
      onPanEnd: (details) {
        setState(() {
          _pressed = false;
          _dragging = false;
        });
        _velocity = details.velocity.pixelsPerSecond * 0.45;
        if (_velocity.distance > 480) {
          _velocity = _velocity / _velocity.distance * 480;
        }
        _startSpring();
      },
      onPanCancel: () {
        setState(() {
          _pressed = false;
          _dragging = false;
        });
        _startSpring();
      },
      child: Transform.translate(
        offset: _offset,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: _pressed ? 1.0 : 0.0),
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutBack,
          builder: (context, v, child) {
            final base = widget.selected ? 1.14 : 1.0;
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(
                base + 0.22 * v,
                base - 0.32 * v,
                1,
              ),
              child: child,
            );
          },
          child: Container(
            width: 68,
            height: 68,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
              border: widget.selected
                  ? Border.all(color: Colors.white, width: 4)
                  : null,
              boxShadow: [
                BoxShadow(
                  color: widget.color.withValues(alpha: 0.55),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Text(
              '${widget.minutes}m',
              style: const TextStyle(
                color: Color(0xFF111111),
                fontWeight: FontWeight.w900,
                fontSize: 17,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Settings: language, appearance, About link, and shake-reactive toys.
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.language,
    required this.themeMode,
    required this.onMenu,
    required this.onLanguage,
    required this.onTheme,
    required this.onSelectPage,
    this.trailing,
  });

  final AppLanguage language;
  final ThemeMode themeMode;
  final VoidCallback onMenu;
  final ValueChanged<AppLanguage> onLanguage;
  final ValueChanged<ThemeMode> onTheme;
  final ValueChanged<OrbitPage> onSelectPage;
  final Widget? trailing;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  int _gearJump = 0;
  int _burst = 0;
  OrbitBurst? _burstEvent;
  final _neighborSignal = ValueNotifier<int>(0);

  @override
  void dispose() {
    _neighborSignal.dispose();
    super.dispose();
  }

  void _sparkle(Color color, [Offset? frac]) {
    setState(() {
      _burstEvent = OrbitBurst(
        id: ++_burst,
        color: color,
        originFraction: frac,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lang = widget.language;
    return Stack(
      children: [
        Positioned.fill(
          child: OrbitFireworks(burstSignal: _burst, burstEvent: _burstEvent),
        ),
        SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                _PageHeader(
                  title: null,
                  onMenu: widget.onMenu,
                  trailing: widget.trailing,
                  toy: OrbitToy(
                    kind: ToyKind.torus,
                    asset: 'assets/svg/gear-violet.svg',
                    size: 64,
                    label: 'Cincin pengaturan',
                    color: violet,
                    secondary: cyan,
                    jumpSignal: _gearJump,
                    onSparkle: (c) => _sparkle(c, const Offset(0.86, 0.10)),
                  ),
                ),
                const SizedBox(height: 22),
                _SettingCard(
                  toy: OrbitToy(
                    kind: ToyKind.orb,
                    size: 72,
                    label: 'Bulan bahasa',
                    color: cyan,
                    secondary: lime,
                    neighborSignal: _neighborSignal,
                    onSparkle: (c) => _sparkle(c, const Offset(0.20, 0.22)),
                  ),
                  title: lang.language,
                  child: Row(
                    children: [
                      Expanded(
                        child: SquishyPill(
                          label: 'Indonesia',
                          color: widget.language == AppLanguage.id
                              ? coral
                              : const Color(0xFF2A2A2A),
                          textColor: Colors.white,
                          leading: const FlagBadge(uk: false),
                          onPressed: () {
                            setState(() => _gearJump++);
                            widget.onLanguage(AppLanguage.id);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SquishyPill(
                          label: 'English',
                          color: widget.language == AppLanguage.en
                              ? coral
                              : const Color(0xFF2A2A2A),
                          textColor: Colors.white,
                          leading: const FlagBadge(uk: true),
                          onPressed: () {
                            setState(() => _gearJump++);
                            widget.onLanguage(AppLanguage.en);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _SettingCard(
                  toy: OrbitToy(
                    kind: ToyKind.star,
                    size: 72,
                    label: 'Bintang tampilan',
                    color: yellow,
                    secondary: coral,
                    neighborSignal: _neighborSignal,
                    onSparkle: (c) => _sparkle(c, const Offset(0.20, 0.44)),
                  ),
                  title: lang.appearance,
                  child: Row(
                    children: [
                      Expanded(
                        child: SquishyPill(
                          label: lang.dark,
                          color: widget.themeMode == ThemeMode.dark
                              ? coral
                              : const Color(0xFF2A2A2A),
                          textColor: Colors.white,
                          onPressed: () => widget.onTheme(ThemeMode.dark),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SquishyPill(
                          label: lang.light,
                          color: widget.themeMode == ThemeMode.light
                              ? coral
                              : const Color(0xFF2A2A2A),
                          textColor: Colors.white,
                          onPressed: () => widget.onTheme(ThemeMode.light),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SquishyPill(
                          label: lang.system,
                          color: widget.themeMode == ThemeMode.system
                              ? coral
                              : const Color(0xFF2A2A2A),
                          textColor: Colors.white,
                          onPressed: () => widget.onTheme(ThemeMode.system),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => AboutPage(
                          language: widget.language,
                          themeMode: widget.themeMode,
                          onTheme: widget.onTheme,
                          onSelectPage: (page) {
                            Navigator.of(context).pop();
                            widget.onSelectPage(page);
                          },
                        ),
                      ),
                    );
                  },
                  child: _SettingCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    toy: OrbitToy(
                      kind: ToyKind.planet,
                      size: 48,
                      label: 'Planet About',
                      color: cyan,
                      secondary: orange,
                      neighborSignal: _neighborSignal,
                      onSparkle: (c) => _sparkle(c, const Offset(0.20, 0.64)),
                    ),
                    title: 'About',
                    child: const SizedBox.shrink(),
                  ),
                ),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    OrbitToy(
                      kind: ToyKind.capsule,
                      size: 84,
                      label: 'Kapsul pengaturan',
                      color: lime,
                      secondary: violet,
                      neighborSignal: _neighborSignal,
                      onSparkle: (c) => _sparkle(c, const Offset(0.18, 0.85)),
                    ),
                    OrbitToy(
                      kind: ToyKind.planet,
                      size: 112,
                      label: 'Planet pengaturan',
                      neighborSignal: _neighborSignal,
                      onSparkle: (c) => _sparkle(c, const Offset(0.50, 0.85)),
                    ),
                    OrbitToy(
                      kind: ToyKind.blob,
                      size: 72,
                      label: 'Blob pengaturan',
                      color: coral,
                      secondary: yellow,
                      neighborSignal: _neighborSignal,
                      onSparkle: (c) => _sparkle(c, const Offset(0.82, 0.85)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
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
                        lang.menuHint,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ),
                ),
              ],
            ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingCard extends StatefulWidget {
  const _SettingCard({
    required this.toy,
    required this.title,
    required this.child,
    this.trailing,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget toy;
  final String title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  State<_SettingCard> createState() => _SettingCardState();
}

class _SettingCardState extends State<_SettingCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed && !reduced ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        child: Container(
          width: double.infinity,
          padding: widget.padding,
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(32),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  widget.toy,
                  const SizedBox(width: 12),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        style: theme.textTheme.headlineMedium,
                      ),
                    ),
                  ),
                  ?widget.trailing,
                ],
              ),
              if (widget.child is! SizedBox) ...[
                const SizedBox(height: 16),
                widget.child,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class AboutPage extends StatefulWidget {
  const AboutPage({
    super.key,
    required this.language,
    required this.themeMode,
    required this.onTheme,
    required this.onSelectPage,
  });

  final AppLanguage language;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onTheme;
  final ValueChanged<OrbitPage> onSelectPage;

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _burst = 0;
  OrbitBurst? _burstEvent;
  bool _infoPressed = false;
  bool _tagPressed = false;
  bool _gitPressed = false;
  final _neighborSignal = ValueNotifier<int>(0);

  @override
  void dispose() {
    _neighborSignal.dispose();
    super.dispose();
  }

  void _sparkle(Color color, [Offset? frac]) {
    setState(() {
      _burstEvent = OrbitBurst(
        id: ++_burst,
        color: color,
        originFraction: frac,
      );
    });
  }

  void _openGithub() {
    HapticFeedback.lightImpact();
    unawaited(
      Clipboard.setData(
        const ClipboardData(text: 'https://github.com/nanditosetyawan'),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.language.isId
              ? 'Disalin: github.com/nanditosetyawan'
              : 'Copied: github.com/nanditosetyawan',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      key: _scaffoldKey,
      drawerScrimColor: Colors.black.withValues(alpha: .45),
      drawer: OrbitDrawer(
        page: OrbitPage.settings,
        language: widget.language,
        onSelect: (page) {
          _scaffoldKey.currentState?.closeDrawer();
          widget.onSelectPage(page);
        },
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: OrbitFireworks(burstSignal: _burst, burstEvent: _burstEvent),
          ),
          SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                  OrbitHeader(
                    onMenu: () => _scaffoldKey.currentState?.openDrawer(),
                    trailing: IconButton(
                      tooltip: dark ? 'Mode putih' : 'Mode hitam',
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        widget.onTheme(
                          dark ? ThemeMode.light : ThemeMode.dark,
                        );
                      },
                      icon: Icon(
                        dark
                            ? Icons.wb_sunny_outlined
                            : Icons.nightlight_round,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    children: [
                      Text(
                        'About',
                        style: theme.textTheme.displayLarge?.copyWith(
                          fontSize: 44,
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTapDown: (_) => setState(() => _infoPressed = true),
                        onTapUp: (_) {
                          HapticFeedback.selectionClick();
                          setState(() => _infoPressed = false);
                          _sparkle(cyan, const Offset(0.36, 0.16));
                        },
                        onTapCancel: () => setState(() => _infoPressed = false),
                        child: AnimatedScale(
                          scale: _infoPressed && !reduced ? 0.84 : 1.0,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.elasticOut,
                          child: Container(
                            width: 30,
                            height: 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: theme.colorScheme.onSurface,
                                width: 1.5,
                              ),
                            ),
                            child: const Text(
                              'i',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      OrbitToy(
                        kind: ToyKind.planet,
                        size: 84,
                        label: 'Planet About',
                        color: cyan,
                        secondary: coral,
                        neighborSignal: _neighborSignal,
                        onSparkle: (c) =>
                            _sparkle(c, const Offset(0.84, 0.18)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  GestureDetector(
                    onTapDown: (_) => setState(() => _gitPressed = true),
                    onTapUp: (_) {
                      setState(() => _gitPressed = false);
                      _openGithub();
                    },
                    onTapCancel: () => setState(() => _gitPressed = false),
                    child: AnimatedScale(
                      scale: _gitPressed && !reduced ? 0.97 : 1.0,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.elasticOut,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(28),
                        ),
                        child: Row(
                          children: [
                            SvgPicture.asset(
                              'assets/svg/icon-github.svg',
                              width: 52,
                              height: 52,
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Text(
                                'github.com/nanditosetyawan',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.language.isId
                              ? 'ORBIT adalah aplikasi alarm, stopwatch, dan timer interaktif dengan mainan 3D yang responsif terhadap sentuhan, tarikan, dan guncangan perangkat. Dirancang agar tetap rapi, ringan, dan siap berbunyi tepat waktu.'
                              : 'ORBIT is an interactive alarm, stopwatch, and timer app featuring 3D toys that react to touch, drag, and device shakes. Crafted to stay clean, light, and right on time.',
                          style: theme.textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          widget.language.isId
                              ? 'Terima kasih banyak untuk semua dukungan, masukan, dan waktu yang sudah diluangkan untuk mencoba serta menyempurnakan ORBIT.'
                              : 'Thank you very much for all the support, feedback, and time spent testing and refining ORBIT.',
                          style: theme.textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Text(
                              'Build Release',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontSize: 12,
                              ),
                            ),
                            const Spacer(),
                            GestureDetector(
                              onTapDown: (_) =>
                                  setState(() => _tagPressed = true),
                              onTapUp: (_) {
                                HapticFeedback.lightImpact();
                                setState(() => _tagPressed = false);
                                _sparkle(lime, const Offset(0.76, 0.56));
                              },
                              onTapCancel: () =>
                                  setState(() => _tagPressed = false),
                              child: AnimatedScale(
                                scale: _tagPressed && !reduced ? 0.90 : 1.0,
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.elasticOut,
                                child: SvgPicture.asset(
                                  'assets/svg/tag-versi-v1.svg',
                                  width: 68,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      OrbitToy(
                        kind: ToyKind.capsule,
                        size: 84,
                        label: 'Kapsul About',
                        color: lime,
                        secondary: cyan,
                        neighborSignal: _neighborSignal,
                        onSparkle: (c) =>
                            _sparkle(c, const Offset(0.18, 0.88)),
                      ),
                      OrbitToy(
                        kind: ToyKind.blob,
                        size: 104,
                        label: 'Blob About',
                        color: lime,
                        secondary: yellow,
                        neighborSignal: _neighborSignal,
                        onSparkle: (c) =>
                            _sparkle(c, const Offset(0.50, 0.88)),
                      ),
                      OrbitToy(
                        kind: ToyKind.blob,
                        size: 76,
                        label: 'Blob coral About',
                        color: coral,
                        secondary: yellow,
                        neighborSignal: _neighborSignal,
                        onSparkle: (c) =>
                            _sparkle(c, const Offset(0.82, 0.88)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                ],
              ),
                    ),
                  ),
                ],
              ),
          ),
        ],
      ),
    );
  }
}
