import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'orbit_native.dart';

enum ToyKind { planet, orb, capsule, torus, star, blob }

/// Tracks active pointer contact on any [OrbitToy] so enclosing scrollables
/// (like AlarmHome's ListView) yield upward/downward drags immediately.
final ValueNotifier<bool> orbitToyPointerActive = ValueNotifier<bool>(false);

class OrbitBurst {
  const OrbitBurst({
    required this.id,
    this.color,
    this.originFraction,
    this.big = false,
  });

  final int id;
  final Color? color;
  final Offset? originFraction;
  final bool big;
}

class _TrailDot {
  _TrailDot(this.pos, this.born, this.color);
  final Offset pos;
  final Duration born;
  final Color color;
}

/// A decorative 2.5D/3D object that can be dragged, thrown, squashed, and
/// tossed by the device's accelerometer. Always springs cleanly back home.
class OrbitToy extends StatefulWidget {
  const OrbitToy({
    super.key,
    required this.kind,
    required this.size,
    required this.label,
    this.color = const Color(0xFF35C4DC),
    this.secondary = const Color(0xFFB7F04A),
    this.onPoke,
    this.onSparkle,
    this.asset,
    this.jumpSignal = 0,
    this.blinkSignal = 0,
    this.spinSpeed = 1.0,
    this.agitation = 0.0,
    this.ringing = false,
    this.highlight = false,
    this.splitOnTap = false,
    this.shakeScale = 1.0,
    this.maxDrag = 150.0,
    this.neighborSignal,
  });

  final ToyKind kind;
  final double size;
  final String label;
  final Color color;
  final Color secondary;
  final VoidCallback? onPoke;
  final ValueChanged<Color>? onSparkle;
  final String? asset;
  final int jumpSignal;
  final int blinkSignal;
  final double spinSpeed;
  final double agitation;
  final bool ringing;
  final bool highlight;
  final bool splitOnTap;
  final double shakeScale;
  final double maxDrag;
  final ValueNotifier<int>? neighborSignal;

  @override
  State<OrbitToy> createState() => _OrbitToyState();
}

class _OrbitToyState extends State<OrbitToy> with TickerProviderStateMixin {
  static final Set<_OrbitToyState> _activeToys = {};

  late final Ticker _ticker;
  late final AnimationController _idle;
  late final AnimationController _shine;
  late final AnimationController _split;
  late final AnimationController _blink;

  Offset _offset = Offset.zero;
  Offset _velocity = Offset.zero;
  Duration? _lastTick;
  bool _pressed = false;
  bool _dragging = false;
  double _spin = 0;
  double _spinVelocity = 0;
  double _ringTilt = 0;
  double _ringTiltVelocity = 0;
  double _planetPhase = 0;
  int _tapStreak = 0;
  DateTime _lastTapAt = DateTime.fromMillisecondsSinceEpoch(0);
  int _lastSeenShakeId = 0;
  int _lastSeenNeighbor = 0;
  bool _emitLandingSparkle = false;
  final List<_TrailDot> _trail = [];
  Duration _clock = Duration.zero;

  late final double _phaseOffset;
  late final double _shakeFactor;
  late final math.Random _rng;
  bool _reducedMotionCached = false;
  DateTime _lastCollisionAt = DateTime.fromMillisecondsSinceEpoch(0);

  bool get _reducedMotion => _reducedMotionCached;
  bool get _isPlanet => widget.kind == ToyKind.planet;

  @override
  void initState() {
    super.initState();
    _activeToys.add(this);
    _phaseOffset = ((widget.label.hashCode.abs() % 100) / 100.0) * math.pi * 2;
    _rng = math.Random(widget.label.hashCode ^ 17);
    _shakeFactor = 0.78 + _rng.nextDouble() * 0.44;
    _ticker = createTicker(_tick);
    _idle = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    );
    _shine = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _split = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _blink = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );

    _idle.addListener(_onIdleTick);
    _lastSeenShakeId = orbitShakeVector.value.id;
    orbitShakeVector.addListener(_handleShake);
    _lastSeenNeighbor = widget.neighborSignal?.value ?? 0;
    widget.neighborSignal?.addListener(_handleNeighborWave);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotionCached = MediaQuery.disableAnimationsOf(context);
    if (_reducedMotionCached) {
      _idle.stop();
    } else if (!_idle.isAnimating && !_dragging && !_pressed) {
      _idle.repeat();
    }
  }

  double _prevIdleVal = 0;

  void _onIdleTick() {
    if (!mounted) return;
    final current = _idle.value;
    var delta = current - _prevIdleVal;
    if (delta < 0) delta += 1.0;
    _prevIdleVal = current;
    if (!_reducedMotion && _isPlanet && !_dragging && !_pressed) {
      final mult = widget.ringing ? 2.2 : widget.spinSpeed.clamp(0.5, 6.0);
      _planetPhase = (_planetPhase + delta * math.pi * 2 * mult) % (math.pi * 2);
    }
  }

  @override
  void didUpdateWidget(OrbitToy oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.jumpSignal != oldWidget.jumpSignal) {
      _triggerExternalJump(fromParent: true);
    }
    if (widget.blinkSignal != oldWidget.blinkSignal && !_reducedMotion) {
      _blink.forward(from: 0);
    }
    if (widget.neighborSignal != oldWidget.neighborSignal) {
      oldWidget.neighborSignal?.removeListener(_handleNeighborWave);
      _lastSeenNeighbor = widget.neighborSignal?.value ?? 0;
      widget.neighborSignal?.addListener(_handleNeighborWave);
    }
  }

  @override
  void dispose() {
    _activeToys.remove(this);
    orbitShakeVector.removeListener(_handleShake);
    widget.neighborSignal?.removeListener(_handleNeighborWave);
    _ticker.dispose();
    _idle.dispose();
    _shine.dispose();
    _split.dispose();
    _blink.dispose();
    super.dispose();
  }

  void _handleShake() {
    final sample = orbitShakeVector.value;
    if (!mounted || sample.id == _lastSeenShakeId) return;
    _lastSeenShakeId = sample.id;
    if (_reducedMotion) {
      _blink.forward(from: 0);
      return;
    }
    // Toss the toy along the physical acceleration vector + organic jitter,
    // constrained by widget.shakeScale (tighter for Timer dial toys).
    final scale = widget.shakeScale * _shakeFactor;
    final jitterX = (_rng.nextDouble() - 0.5) * 180;
    final jitterY = (_rng.nextDouble() - 0.5) * 180;
    _velocity += Offset(
      (sample.dx * 64 + jitterX) * scale,
      (sample.dy * 64 + jitterY) * scale,
    );
    final maxV = 1550.0 * widget.shakeScale.clamp(0.42, 1.0);
    if (_velocity.distance > maxV) {
      _velocity = _velocity / _velocity.distance * maxV;
    }
    _spinVelocity += ((sample.dx - sample.dy) * 0.42).clamp(-6.5, 6.5) * scale;
    if (_isPlanet) {
      _ringTiltVelocity += (sample.dx * 0.36).clamp(-5.2, 5.2);
    }
    _startPhysics();
  }

  void _handleNeighborWave() {
    final signal = widget.neighborSignal;
    if (!mounted || signal == null || signal.value == _lastSeenNeighbor) return;
    _lastSeenNeighbor = signal.value;
    if (_reducedMotion || _dragging || _pressed) return;
    _velocity += Offset(
      (_rng.nextDouble() - 0.5) * 80 * widget.shakeScale,
      -95 * widget.shakeScale,
    );
    _spinVelocity += (_rng.nextDouble() - 0.5) * 1.8;
    _startPhysics();
  }

  void _triggerExternalJump({bool strong = false, bool fromParent = false}) {
    if (!mounted) return;
    if (_reducedMotion) {
      _blink.forward(from: 0);
      return;
    }
    final power = (strong ? 320.0 : 260.0) * widget.shakeScale.clamp(0.45, 1.0);
    _velocity += Offset((_rng.nextDouble() - 0.5) * 130 * widget.shakeScale, -power);
    _spinVelocity += (_rng.nextDouble() - 0.5) * 4.5;
    if (_isPlanet) {
      _shine.forward(from: 0);
      _ringTiltVelocity += _ringTilt >= 0 ? -3.6 : 3.6;
    }
    if (!fromParent) {
      widget.onSparkle?.call(widget.color);
    }
    _startPhysics();
  }

  void _startPhysics() {
    _lastTick = null;
    if (!_ticker.isActive) _ticker.start();
  }

  Offset? _screenCenter() {
    if (!mounted) return null;
    final ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) return null;
    return ro.localToGlobal(ro.size.center(Offset.zero)) + _offset;
  }

  double get _collisionRadius => widget.size * 0.42;

  void _resolveCollisions({required double impactSpeed}) {
    if (_reducedMotion || !mounted) return;
    final myCenter = _screenCenter();
    if (myCenter == null) return;
    final myRoute = ModalRoute.of(context);
    final now = DateTime.now();

    for (final other in List<_OrbitToyState>.from(_activeToys)) {
      if (identical(other, this) ||
          !other.mounted ||
          other._reducedMotion ||
          other._dragging) {
        continue;
      }
      if (ModalRoute.of(other.context) != myRoute) continue;
      if (!TickerMode.of(other.context)) continue;
      final otherCenter = other._screenCenter();
      if (otherCenter == null) continue;

      final delta = otherCenter - myCenter;
      final dist = delta.distance;
      final minDist = _collisionRadius + other._collisionRadius;
      if (dist >= minDist) continue;

      final normal = dist > 0.5 ? delta / dist : const Offset(1, 0);
      final overlap = (minDist - dist).clamp(0.0, 44.0);
      other._receiveCollision(
        normal: normal,
        overlap: overlap,
        speed: impactSpeed,
      );
      if (now.difference(_lastCollisionAt).inMilliseconds > 140) {
        _lastCollisionAt = now;
        if (_dragging) HapticFeedback.selectionClick();
      }
    }
  }

  void _receiveCollision({
    required Offset normal,
    required double overlap,
    required double speed,
  }) {
    if (!mounted || _reducedMotion || _dragging) return;
    final now = DateTime.now();
    final scale = widget.shakeScale.clamp(0.42, 1.0);
    _offset += normal * (overlap * 0.55);
    final maxAllowed = widget.maxDrag * 1.15;
    if (_offset.distance > maxAllowed) {
      _offset = _offset / _offset.distance * maxAllowed;
    }
    if (now.difference(_lastCollisionAt).inMilliseconds > 95) {
      _lastCollisionAt = now;
      _velocity += normal * ((speed * 0.65 + 220.0) * scale);
      if (_velocity.distance > 1450) {
        _velocity = _velocity / _velocity.distance * 1450;
      }
      _spinVelocity += ((normal.dx - normal.dy) * 3.0).clamp(-5.5, 5.5);
      if (_isPlanet) {
        _ringTiltVelocity += (normal.dx * 3.6).clamp(-4.8, 4.8);
      }
      widget.onSparkle?.call(widget.color);
    }
    _startPhysics();
  }

  void _tick(Duration elapsed) {
    _clock = elapsed;
    final last = _lastTick;
    _lastTick = elapsed;
    // Crisp, short-lived trail (130ms max) so dots never linger awkwardly.
    _trail.removeWhere((d) => elapsed - d.born > const Duration(milliseconds: 130));
    if (last == null) return;
    final dt = math.min((elapsed - last).inMicroseconds / 1e6, 0.032);
    if (dt <= 0) return;

    // Smooth underdamped spring: snappy toss, gentle overshoot, clean settle.
    final stiffness = _reducedMotion ? 160.0 : 96.0;
    final damping = _reducedMotion ? 26.0 : 9.6;
    final acceleration = -_offset * stiffness - _velocity * damping;
    _velocity += acceleration * dt;
    _offset += _velocity * dt;

    // Keep shake-tossed offset bounded smoothly inside maxDrag * shakeScale.
    final softCap = widget.maxDrag * widget.shakeScale.clamp(0.3, 1.0);
    if (!_dragging && _offset.distance > softCap) {
      _offset = _offset / _offset.distance * softCap;
      _velocity *= 0.65;
    }

    _spin += _spinVelocity * dt;
    _spinVelocity *= math.pow(0.14, dt).toDouble();
    _spin *= math.pow(0.22, dt).toDouble();

    final ringAccel = -_ringTilt * 40 - _ringTiltVelocity * 4.4;
    _ringTiltVelocity += ringAccel * dt;
    _ringTilt = (_ringTilt + _ringTiltVelocity * dt).clamp(-0.55, 0.55);

    if (_velocity.distance > 45) {
      _resolveCollisions(impactSpeed: _velocity.distance);
    }

    if (_offset.distance < 0.5 &&
        _velocity.distance < 7 &&
        _spin.abs() < 0.004 &&
        _ringTilt.abs() < 0.004 &&
        _ringTiltVelocity.abs() < 0.03 &&
        _trail.isEmpty) {
      _offset = Offset.zero;
      _velocity = Offset.zero;
      _spin = 0;
      _ringTilt = 0;
      _ringTiltVelocity = 0;
      _ticker.stop();
      if (_emitLandingSparkle && !_reducedMotion) {
        _emitLandingSparkle = false;
        HapticFeedback.selectionClick();
        widget.onSparkle?.call(widget.color);
      }
      if (!_reducedMotion && !_idle.isAnimating) {
        _idle.repeat();
      }
    }
    if (mounted) setState(() {});
  }

  /// True 3D spherical planet: round clay body with rotating surface
  /// speckles & 3D orbiting coral ears, curved spherical face projection,
  /// dynamic key/rim lighting, and 3D cylindrical lime ring.
  Widget _planetArt(double phase, double sweep, bool shining) {
    final size = widget.size;
    final cosP = math.cos(phase);
    final sinP = math.sin(phase);
    final faceOpacity = (cosP * 2.3).clamp(0.0, 1.0);

    // 3D ring tilt + pitch wobble: rotates in-plane AND varies vertical depth.
    final ringAngle = (
            (widget.ringing
                    ? math.sin(phase * 4.0) * 0.28
                    : math.sin(phase * 1.5 - 0.5) * 0.22 - 0.14) +
                (_offset.dx * 0.0016).clamp(-0.24, 0.24) +
                _ringTilt)
        .clamp(-0.62, 0.62);
    final ringPitch =
        (0.27 + math.cos(phase * 2.0) * 0.06 + (_offset.dy * 0.0005))
            .clamp(0.18, 0.38);

    return SizedBox(
      width: size * 1.14,
      height: size * 1.14,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 1. Back half of the 3D lime ring (behind the sphere & back ears).
          CustomPaint(
            size: Size(size * 1.14, size * 1.14),
            painter: _Ring3DPainter(
              angle: ringAngle,
              pitch: ringPitch,
              planetPhase: phase,
              backHalf: true,
            ),
          ),
          // 2. 3D sphere + rotating ears + rotating speckles + dynamic lighting.
          CustomPaint(
            size: Size(size, size),
            painter: _Planet3DSpherePainter(
              phase: phase,
              sweep: sweep,
              shining: shining,
              ringAngle: ringAngle,
            ),
          ),
          // 3. Curved 3D face mapped onto the front hemisphere of the sphere.
          if (faceOpacity > 0.01)
            Opacity(
              opacity: faceOpacity,
              child: Transform.translate(
                offset: Offset(
                  sinP * size * 0.31,
                  -size * 0.03 * (1 - cosP.abs()),
                ),
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0022)
                    ..rotateY(sinP * 0.65)
                    ..scaleByDouble(cosP.abs().clamp(0.12, 1.0), 1.0, 1.0, 1.0),
                  child: SvgPicture.asset(
                    'assets/svg/planet-face.svg',
                    width: size * 0.96,
                    height: size * 0.96,
                  ),
                ),
              ),
            ),
          // 4. Front half of the 3D lime ring crossing in front of the planet.
          CustomPaint(
            size: Size(size * 1.14, size * 1.14),
            painter: _Ring3DPainter(
              angle: ringAngle,
              pitch: ringPitch,
              planetPhase: phase,
              backHalf: false,
            ),
          ),
        ],
      ),
    );
  }

  Widget _idleWrap(Widget child) {
    if (_reducedMotion) {
      return _isPlanet ? _planetArt(0, 0.5, false) : child;
    }
    return AnimatedBuilder(
      animation: Listenable.merge([_idle, _shine, _split, _blink]),
      builder: (context, _) {
        final t = _idle.value * math.pi * 2 + _phaseOffset;
        final blinkT = _blink.value;
        final blinkSquash = blinkT > 0 && blinkT < 1
            ? math.sin(blinkT * math.pi) * 0.10
            : 0.0;

        if (_isPlanet) {
          final agitationAmp = widget.ringing ? 6.0 : widget.agitation * 4.5;
          final jitterX = agitationAmp > 0
              ? math.sin(t * (widget.ringing ? 16 : 11)) * agitationAmp
              : 0.0;
          final jitterY = agitationAmp > 0
              ? math.cos(t * (widget.ringing ? 13 : 9)) * (agitationAmp * 0.55)
              : 0.0;
          final bob = _dragging ? 0.0 : math.sin(_planetPhase * 2) * 3.5;
          final ringSquash = widget.ringing
              ? 1.0 + math.sin(t * 14) * 0.05
              : 1.0;
          final sweep = _shine.isAnimating
              ? _shine.value
              : (math.cos(_planetPhase) + 1) / 2;
          return Transform.translate(
            offset: Offset(jitterX, bob + jitterY),
            child: Transform.scale(
              scaleX: ringSquash,
              scaleY: 2.0 - ringSquash,
              child: _planetArt(_planetPhase, sweep, _shine.isAnimating),
            ),
          );
        }

        final bob = _dragging ? 0.0 : math.sin(t * 2) * 3.5;
        final sway = _dragging ? 0.0 : math.sin(t + 0.5) * 0.055;
        final highlightScale = widget.highlight
            ? 1.14 + math.sin(t * 6) * 0.04
            : 1.0;
        Widget content = Transform.translate(
          offset: Offset(0, bob),
          child: Transform.rotate(
            angle: sway,
            child: Transform.scale(
              scaleX: highlightScale + blinkSquash,
              scaleY: highlightScale - blinkSquash * 0.8,
              child: child,
            ),
          ),
        );

        if (widget.splitOnTap && _split.isAnimating) {
          final sep = math.sin(_split.value * math.pi) * (widget.size * 0.24);
          final jump = -math.sin(_split.value * math.pi) * (widget.size * 0.16);
          content = Stack(
            alignment: Alignment.center,
            children: [
              Transform.translate(
                offset: Offset(-sep, jump),
                child: ClipRect(
                  clipper: const _HalfClipper(left: true),
                  child: content,
                ),
              ),
              Transform.translate(
                offset: Offset(sep, jump),
                child: ClipRect(
                  clipper: const _HalfClipper(left: false),
                  child: content,
                ),
              ),
            ],
          );
        }
        return content;
      },
    );
  }

  void _poke() {
    HapticFeedback.lightImpact();
    widget.onPoke?.call();
    widget.onSparkle?.call(widget.color);
    if (widget.neighborSignal != null) {
      widget.neighborSignal!.value++;
    }
    if (_reducedMotion) {
      _blink.forward(from: 0);
      return;
    }

    final now = DateTime.now();
    if (now.difference(_lastTapAt).inMilliseconds < 650) {
      _tapStreak = math.min(_tapStreak + 1, 3);
    } else {
      _tapStreak = 0;
    }
    _lastTapAt = now;

    if (widget.splitOnTap) {
      _split.forward(from: 0);
    }
    if (_isPlanet) {
      _shine.forward(from: 0);
      _ringTiltVelocity += _ringTilt >= 0 ? -3.4 : 3.4;
    }
    final jumpBoost = 1.0 + _tapStreak * 0.24;
    _velocity += Offset(0, -250 * jumpBoost * widget.shakeScale.clamp(0.45, 1.0));
    _spinVelocity += switch (widget.kind) {
      ToyKind.star => 5.6,
      ToyKind.capsule => 6.2,
      _ => 3.2,
    };
    _emitLandingSparkle = true;
    _startPhysics();
  }

  @override
  Widget build(BuildContext context) {
    final speed = _velocity.distance;
    final dist = _offset.distance;
    // Gentle 3D rubbery stretch (max 10%) so 3D toys never flatten weirdly.
    final stretch = _reducedMotion ? 0.0 : (dist / 680).clamp(0.0, 0.10);
    final pullAngle = dist > 2 ? math.atan2(_offset.dy, _offset.dx) : 0.0;

    final squashX = _reducedMotion
        ? (_pressed ? 0.96 : 1.0)
        : (_pressed ? 1.08 : 1.0);
    final squashY = _reducedMotion
        ? (_pressed ? 0.96 : 1.0)
        : (_pressed ? 0.91 : 1.0);
    final tilt = _reducedMotion
        ? 0.0
        : (_offset.dx * 0.0014).clamp(-0.24, 0.24) + _spin;
    final tilt3DY = _reducedMotion
        ? 0.0
        : (-_offset.dx / 280).clamp(-0.32, 0.32);
    final tilt3DX = _reducedMotion
        ? 0.0
        : (_offset.dy / 280).clamp(-0.28, 0.28);
    final shadowShift = _reducedMotion
        ? const Offset(0, 8)
        : Offset(-_offset.dx * 0.14, 10 + _offset.dy * 0.10);
    final shadowScale = _pressed
        ? 0.78
        : (1.0 + dist / 460).clamp(0.85, 1.28);
    final shadowAlpha = (Theme.of(context).brightness == Brightness.dark
            ? 0.55
            : 0.16) *
        (_pressed ? 0.65 : (1.0 - dist / 500).clamp(0.45, 1.0));

    return Semantics(
      button: true,
      label: '${widget.label}. Seret untuk bermain, ketuk untuk memantulkan.',
      onTap: _poke,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) => orbitToyPointerActive.value = true,
          onPointerUp: (_) => orbitToyPointerActive.value = false,
          onPointerCancel: (_) => orbitToyPointerActive.value = false,
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: <Type, GestureRecognizerFactory>{
              TapGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                    () => TapGestureRecognizer(),
                    (instance) {
                      instance
                        ..onTapDown = (_) {
                          _ticker.stop();
                          HapticFeedback.lightImpact();
                          setState(() => _pressed = true);
                        }
                        ..onTapUp = (_) {
                          setState(() => _pressed = false);
                          _poke();
                        }
                        ..onTapCancel = () => setState(() => _pressed = false);
                    },
                  ),
              _EagerPanGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    _EagerPanGestureRecognizer
                  >(
                    () => _EagerPanGestureRecognizer(),
                    (instance) {
                      instance
                        ..onStart = (_) {
                          _ticker.stop();
                          _velocity = Offset.zero;
                          setState(() {
                            _pressed = true;
                            _dragging = true;
                          });
                          HapticFeedback.selectionClick();
                        }
                        ..onUpdate = (details) {
                          setState(() {
                            final next = _offset + details.delta;
                            final d = next.distance;
                            final cap = widget.maxDrag;
                            if (d <= cap) {
                              _offset = next;
                            } else {
                              final excess = d - cap;
                              final damped =
                                  cap + 32 * (1 - math.exp(-excess / 68));
                              _offset = next / d * damped;
                            }
                            if (!_reducedMotion &&
                                details.delta.distance > 5.5) {
                              _trail.add(
                                _TrailDot(_offset, _clock, widget.color),
                              );
                              if (_trail.length > 6) _trail.removeAt(0);
                            }
                          });
                          _resolveCollisions(
                            impactSpeed: (details.delta.distance * 48).clamp(
                              180.0,
                              840.0,
                            ),
                          );
                        }
                        ..onEnd = (details) {
                          orbitToyPointerActive.value = false;
                          setState(() {
                            _pressed = false;
                            _dragging = false;
                            _trail.clear();
                          });
                          _velocity = details.velocity.pixelsPerSecond;
                          if (_velocity.distance > 1250) {
                            _velocity =
                                _velocity / _velocity.distance * 1250;
                          }
                          _spinVelocity +=
                              (_velocity.dx / 260).clamp(-4.8, 4.8);
                          _ringTiltVelocity +=
                              (_velocity.dx / 230).clamp(-4.5, 4.5);
                          _emitLandingSparkle = true;
                          if (widget.neighborSignal != null) {
                            widget.neighborSignal!.value++;
                          }
                          HapticFeedback.lightImpact();
                          _startPhysics();
                        }
                        ..onCancel = () {
                          orbitToyPointerActive.value = false;
                          setState(() {
                            _pressed = false;
                            _dragging = false;
                            _trail.clear();
                          });
                          _startPhysics();
                        };
                    },
                  ),
            },
            child: SizedBox(
            width: math.max(widget.size, 48),
            height: math.max(widget.size, 48),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                if (_trail.isNotEmpty)
                  for (var i = 0; i < _trail.length; i++)
                    Transform.translate(
                      offset: _trail[i].pos,
                      child: Container(
                        width: 2.5 + (i / _trail.length) * 3.5,
                        height: 2.5 + (i / _trail.length) * 3.5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _trail[i].color.withValues(
                            alpha: (i + 1) / _trail.length * 0.45,
                          ),
                        ),
                      ),
                    ),
                Transform.translate(
                  offset: shadowShift,
                  child: Transform.scale(
                    scaleX: shadowScale,
                    scaleY: shadowScale,
                    child: Container(
                      width: widget.size * 0.62,
                      height: widget.size * 0.16,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: shadowAlpha),
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: dist > 12
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: shadowAlpha * 0.6,
                                  ),
                                  blurRadius: (dist / 12).clamp(4, 18),
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ),
                ),
                Transform.translate(
                  offset: _offset,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0022)
                      ..rotateY(tilt3DY)
                      ..rotateX(tilt3DX),
                    child: Transform.rotate(
                      angle: tilt,
                      child: Transform.rotate(
                        angle: pullAngle,
                        child: Transform.scale(
                          scaleX: 1 + stretch,
                          scaleY: 1 - stretch * 0.45,
                          child: Transform.rotate(
                            angle: -pullAngle,
                            child: Transform.scale(
                              scaleX: squashX,
                              scaleY: squashY,
                              child: _idleWrap(
                                _ToyArt(
                                  asset: widget.asset,
                                  kind: widget.kind,
                                  size: widget.size,
                                  color: widget.color,
                                  secondary: widget.secondary,
                                  look: Offset(
                                    (_offset.dx / 60).clamp(-1, 1),
                                    (_offset.dy / 60).clamp(-1, 1),
                                  ),
                                  excited: _pressed || speed > 420,
                                  highlight: widget.highlight,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }
}

/// Renders the planet as a genuine 3D clay sphere with orbiting 3D ears,
/// rotating longitude speckles, dynamic 3D specular highlight, rim light,
/// and ring cast shadow.
class _Planet3DSpherePainter extends CustomPainter {
  const _Planet3DSpherePainter({
    required this.phase,
    required this.sweep,
    required this.shining,
    required this.ringAngle,
  });

  final double phase;
  final double sweep;
  final bool shining;
  final double ringAngle;

  void _drawEar(
    Canvas canvas,
    Offset center,
    double earR,
    double depthFactor,
  ) {
    final basePaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.38),
        radius: 0.95,
        colors: [
          Color.lerp(const Color(0xFFFFB8A8), const Color(0xFFE04838), 1 - depthFactor)!,
          Color.lerp(const Color(0xFFFF6B57), const Color(0xFFB82B1E), 1 - depthFactor)!,
          const Color(0xFFC42B1C),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: earR));
    canvas.drawCircle(center, earR, basePaint);
    if (depthFactor > 0.4) {
      canvas.drawOval(
        Rect.fromCenter(
          center: center + Offset(-earR * 0.25, -earR * 0.28),
          width: earR * 0.72,
          height: earR * 0.46,
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.52 * depthFactor),
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.51;
    final r = size.width * 0.34;
    final sphereRect = Rect.fromCircle(center: Offset(cx, cy), radius: r);

    // Compute 3D positions of the two coral ears on the upper hemisphere.
    final ears = <({double x, double y, double z})>[];
    for (final offsetLon in [-0.58, 0.58]) {
      final lon = phase + offsetLon;
      final z = math.cos(lon);
      final x = math.sin(lon) * r * 0.76;
      final y = -r * 0.84 + (1 - z) * r * 0.10;
      ears.add((x: x, y: y, z: z));
    }

    // 1. Back ears (behind sphere when rotated past 90°).
    for (final ear in ears) {
      if (ear.z < 0) {
        _drawEar(
          canvas,
          Offset(cx + ear.x, cy + ear.y),
          r * 0.21,
          (ear.z + 1) * 0.4,
        );
      }
    }

    // 2. Main 3D clay sphere with studio key light + terminator + rim light.
    canvas.save();
    canvas.clipPath(Path()..addOval(sphereRect));

    canvas.drawCircle(
      Offset(cx, cy),
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.34, -0.36),
          radius: 1.05,
          colors: [
            Color(0xFFFFCFC4),
            Color(0xFFFF8676),
            Color(0xFFFF5A4E),
            Color(0xFFD63226),
            Color(0xFF9C1B12),
          ],
          stops: [0.0, 0.22, 0.52, 0.82, 1.0],
        ).createShader(sphereRect),
    );

    // Rotating 3D clay speckles/bands across the sphere so surface motion is unmistakable.
    const dots = [
      (lat: -0.35, lon: 0.4, rad: 0.045, bright: true),
      (lat: 0.28, lon: 1.15, rad: 0.055, bright: false),
      (lat: -0.15, lon: 1.9, rad: 0.04, bright: true),
      (lat: 0.42, lon: 2.55, rad: 0.05, bright: true),
      (lat: -0.45, lon: 3.1, rad: 0.048, bright: false),
      (lat: 0.12, lon: 3.85, rad: 0.052, bright: true),
      (lat: -0.25, lon: 4.5, rad: 0.04, bright: false),
      (lat: 0.36, lon: 5.2, rad: 0.046, bright: true),
      (lat: 0.05, lon: 5.8, rad: 0.036, bright: true),
    ];
    for (final d in dots) {
      final lon = d.lon + phase;
      final z = math.cos(lon);
      if (z <= 0.05) continue;
      final cosLat = math.cos(d.lat);
      final px = cx + r * cosLat * math.sin(lon) * 0.92;
      final py = cy + r * math.sin(d.lat) * 0.92;
      final dotW = r * d.rad * 2 * z.clamp(0.2, 1.0);
      final dotH = r * d.rad * 2;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(px, py), width: dotW, height: dotH),
        Paint()
          ..color = (d.bright ? Colors.white : const Color(0xFF7A1408))
              .withValues(alpha: 0.15 * z),
      );
    }

    // Subtle cast shadow on the front-lower surface from the ring.
    canvas.save();
    canvas.translate(cx, cy + r * 0.24);
    canvas.rotate(ringAngle);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 2.4, height: r * 0.42),
      Paint()
        ..color = const Color(0xFF5A0E08).withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.restore();

    // Dynamic sweeping glossy sheen + fixed studio specular highlight.
    final shineX = cx + (-0.52 + sweep * 1.04) * r;
    canvas.save();
    canvas.translate(shineX, cy - r * 0.18);
    canvas.rotate(0.45);
    canvas.drawRect(
      Rect.fromCenter(center: Offset.zero, width: r * 0.55, height: r * 2.4),
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.0),
            Colors.white.withValues(alpha: shining ? 0.52 : 0.18),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(
          Rect.fromCenter(center: Offset.zero, width: r * 0.55, height: r * 2.4),
        ),
    );
    canvas.restore();

    // Top-left 3D clay gloss spot.
    canvas.save();
    canvas.translate(cx - r * 0.38, cy - r * 0.44);
    canvas.rotate(-0.45);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 0.72, height: r * 0.36),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.42)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.restore();

    // Bottom-right rim bounce light from the lime ring.
    canvas.drawArc(
      sphereRect.deflate(r * 0.04),
      0.25,
      1.6,
      false,
      Paint()
        ..color = const Color(0xFFD5FF7A).withValues(alpha: 0.30)
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.09
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    canvas.restore();

    // 3. Front ears (in front of the sphere).
    for (final ear in ears) {
      if (ear.z >= 0) {
        _drawEar(
          canvas,
          Offset(cx + ear.x, cy + ear.y),
          r * 0.21,
          0.45 + ear.z * 0.55,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Planet3DSpherePainter oldDelegate) =>
      phase != oldDelegate.phase ||
      sweep != oldDelegate.sweep ||
      shining != oldDelegate.shining ||
      ringAngle != oldDelegate.ringAngle;
}

/// Renders the back or front arc of the lime ring with 3D cylindrical lighting
/// (underside depth shadow, vibrant lime body, glossy specular highlight).
class _Ring3DPainter extends CustomPainter {
  const _Ring3DPainter({
    required this.angle,
    required this.pitch,
    required this.planetPhase,
    required this.backHalf,
  });

  final double angle;
  final double pitch;
  final double planetPhase;
  final bool backHalf;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.57;
    final rx = size.width * 0.44;
    final ry = rx * pitch;
    final strokeW = size.width * 0.068;

    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(angle);

    final rect = Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2);
    final startAngle = backHalf ? math.pi : 0.0;
    const sweepAngle = math.pi;

    // 1. Dark lime underside depth offset slightly downward.
    canvas.drawArc(
      rect.shift(Offset(0, strokeW * 0.22)),
      startAngle,
      sweepAngle,
      false,
      Paint()
        ..color = backHalf ? const Color(0xFF4F7D0C) : const Color(0xFF669B12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round,
    );

    // 2. Main 3D lime tube body with directional light gradient.
    final sheenPos = math.sin(planetPhase) * 0.35;
    canvas.drawArc(
      rect,
      startAngle,
      sweepAngle,
      false,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment(-0.8 + sheenPos, -0.5),
          end: Alignment(0.8 + sheenPos, 0.8),
          colors: backHalf
              ? const [
                  Color(0xFF83BC1E),
                  Color(0xFF6EA314),
                  Color(0xFF93CC26),
                ]
              : const [
                  Color(0xFFCCF868),
                  Color(0xFFA6E22E),
                  Color(0xFF84BE1A),
                ],
        ).createShader(rect.inflate(strokeW))
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round,
    );

    // 3. Top glossy specular highlight along the upper edge of the ring tube.
    canvas.drawArc(
      rect.shift(Offset(0, -strokeW * 0.22)),
      startAngle + 0.14,
      sweepAngle - 0.28,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: backHalf ? 0.22 : 0.48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW * 0.28
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(_Ring3DPainter oldDelegate) =>
      angle != oldDelegate.angle ||
      pitch != oldDelegate.pitch ||
      planetPhase != oldDelegate.planetPhase ||
      backHalf != oldDelegate.backHalf;
}

class _EagerPanGestureRecognizer extends PanGestureRecognizer {
  Offset? _downPos;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _downPos = event.position;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent && _downPos != null) {
      if ((event.position - _downPos!).distance > 5.0) {
        resolve(GestureDisposition.accepted);
      }
    }
    super.handleEvent(event);
  }
}

class _HalfClipper extends CustomClipper<Rect> {
  const _HalfClipper({required this.left});
  final bool left;

  @override
  Rect getClip(Size size) => left
      ? Rect.fromLTWH(0, 0, size.width / 2, size.height)
      : Rect.fromLTWH(size.width / 2, 0, size.width / 2, size.height);

  @override
  bool shouldReclip(_HalfClipper oldClipper) => left != oldClipper.left;
}

class _ToyArt extends StatelessWidget {
  const _ToyArt({
    this.asset,
    required this.kind,
    required this.size,
    required this.color,
    required this.secondary,
    required this.look,
    required this.excited,
    this.highlight = false,
  });

  final String? asset;
  final ToyKind kind;
  final double size;
  final Color color;
  final Color secondary;
  final Offset look;
  final bool excited;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (asset != null && asset!.endsWith('.svg')) {
      child = SvgPicture.asset(asset!, width: size, height: size);
    } else if (asset != null && kind != ToyKind.planet) {
      child = Image.asset(
        asset!,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      );
    } else {
      final svg = switch (kind) {
        ToyKind.orb => 'assets/svg/orb-cyan.svg',
        ToyKind.capsule => 'assets/svg/kapsul-lime-violet.svg',
        ToyKind.torus => 'assets/svg/torus-violet-cyan.svg',
        ToyKind.star => 'assets/svg/bintang-kuning.svg',
        ToyKind.blob => 'assets/svg/blob-coral.svg',
        ToyKind.planet => 'assets/svg/menu-alarm-planet.svg',
      };
      child = SvgPicture.asset(svg, width: size, height: size);
    }

    if (!highlight) return child;
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.72),
            blurRadius: 16,
            spreadRadius: 2,
          ),
        ],
      ),
      child: child,
    );
  }
}

class OrbitFireworks extends StatefulWidget {
  const OrbitFireworks({
    super.key,
    this.burstSignal = 0,
    this.burstEvent,
    this.ambientIntervalMs,
  });

  final int burstSignal;
  final OrbitBurst? burstEvent;
  final int? ambientIntervalMs;

  @override
  State<OrbitFireworks> createState() => _OrbitFireworksState();
}

class _Burst {
  _Burst(this.origin, this.color, this.start, this.seed, {this.big = false});
  final Offset origin;
  final Color color;
  final Duration start;
  final int seed;
  final bool big;
}

class _OrbitFireworksState extends State<OrbitFireworks>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final List<_Burst> _bursts = [];
  Duration _now = Duration.zero;
  Duration _nextAmbient = const Duration(milliseconds: 1400);
  final _random = math.Random(27);
  Size _size = const Size(360, 292);
  static const _colors = [
    Color(0xFFFF6B57),
    Color(0xFFB7F04A),
    Color(0xFF35C4DC),
    Color(0xFFFFC94D),
    Color(0xFF9B7BFF),
  ];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      _now = elapsed;
      if (elapsed >= _nextAmbient) {
        _spawn(ambient: true);
        final base = widget.ambientIntervalMs ?? 2600;
        _nextAmbient = elapsed +
            Duration(milliseconds: base + _random.nextInt(base));
      }
      _bursts.removeWhere(
        (b) => elapsed - b.start > const Duration(milliseconds: 1750),
      );
      if (mounted && _bursts.isNotEmpty) setState(() {});
    })..start();
  }

  @override
  void didUpdateWidget(OrbitFireworks oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.burstSignal != oldWidget.burstSignal) {
      _spawn(ambient: false);
    }
    if (widget.burstEvent != null &&
        widget.burstEvent?.id != oldWidget.burstEvent?.id) {
      _spawn(
        ambient: false,
        color: widget.burstEvent!.color,
        originFraction: widget.burstEvent!.originFraction,
        big: widget.burstEvent!.big,
      );
    }
  }

  void _spawn({
    required bool ambient,
    Color? color,
    Offset? originFraction,
    bool big = false,
  }) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    final size = _size;
    final origin = originFraction != null
        ? Offset(size.width * originFraction.dx, size.height * originFraction.dy)
        : (ambient
              ? Offset(
                  size.width * (0.14 + _random.nextDouble() * 0.72),
                  size.height * (0.10 + _random.nextDouble() * 0.34),
                )
              : Offset(size.width / 2, size.height * 0.34));
    _bursts.add(
      _Burst(
        origin,
        color ?? _colors[_random.nextInt(_colors.length)],
        _now,
        _random.nextInt(1 << 30),
        big: big,
      ),
    );
    if (_bursts.length > 7) _bursts.removeAt(0);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        return IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: _FireworksPainter(
                bursts: List.of(_bursts),
                now: _now,
                dark: dark,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FireworksPainter extends CustomPainter {
  _FireworksPainter({
    required this.bursts,
    required this.now,
    required this.dark,
  });

  final List<_Burst> bursts;
  final Duration now;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    for (final burst in bursts) {
      final t = (now - burst.start).inMilliseconds / 1700;
      if (t < 0 || t > 1) continue;
      final random = math.Random(burst.seed);
      final particles = burst.big ? 86 : 64;
      final speedScale = burst.big ? 1.35 : 1.0;
      final ease = 1 - math.pow(1 - t, 3).toDouble();
      // On light backgrounds, darken bright pastels slightly and use normal
      // srcOver blending so streaks stay crisp and vibrant instead of fading
      // into white via BlendMode.plus.
      final sparkColor = dark
          ? burst.color
          : Color.lerp(burst.color, Colors.black, 0.18)!;
      final blend = dark ? BlendMode.plus : BlendMode.srcOver;
      for (var i = 0; i < particles; i++) {
        final angle =
            (i / particles) * math.pi * 2 + (random.nextDouble() - 0.5) * 0.35;
        final speed = (52 + random.nextDouble() * 88) * speedScale;
        final dir = Offset(math.cos(angle), math.sin(angle));
        final gravity = Offset(0, 74 * t * t);
        final head = burst.origin + dir * speed * ease + gravity;
        for (var s = 0; s < 7; s++) {
          final back = (t - s * 0.022).clamp(0.0, 1.0);
          final backEase = 1 - math.pow(1 - back, 3).toDouble();
          final point =
              burst.origin +
              dir * speed * backEase +
              Offset(0, 74 * back * back);
          final fade = (1 - t) * (1 - s / 7);
          final twinkle =
              0.72 + 0.28 * math.sin(now.inMilliseconds / 38 + i * 2.7);
          final alpha = (fade * twinkle).clamp(0.0, 1.0);
          if (dark) {
            canvas.drawCircle(
              point,
              4.6 - s * 0.45,
              Paint()
                ..color = sparkColor.withValues(alpha: alpha * 0.30)
                ..blendMode = blend
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
            );
          }
          canvas.drawCircle(
            point,
            (dark ? 1.9 : 2.3) - s * 0.20,
            Paint()
              ..blendMode = blend
              ..color = sparkColor.withValues(alpha: alpha),
          );
          if (s == 0) {
            canvas.drawCircle(
              head,
              dark ? 1.35 : 1.5,
              Paint()
                ..blendMode = blend
                ..color = (dark ? Colors.white : sparkColor).withValues(
                  alpha: alpha,
                ),
            );
          }
        }
      }
      if (t < 0.16) {
        final flash = 1 - t / 0.16;
        canvas.drawCircle(
          burst.origin,
          26 * flash + 4,
          Paint()
            ..color = sparkColor.withValues(alpha: (dark ? 0.55 : 0.35) * flash)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
        );
        canvas.drawCircle(
          burst.origin,
          6 * flash + 1.5,
          Paint()
            ..color = (dark ? Colors.white : sparkColor).withValues(
              alpha: 0.9 * flash,
            ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FireworksPainter oldDelegate) =>
      now != oldDelegate.now ||
      bursts.length != oldDelegate.bursts.length ||
      dark != oldDelegate.dark;
}

/// Falling colorful ribbon confetti used when Timer finishes.
class OrbitConfetti extends StatefulWidget {
  const OrbitConfetti({super.key, required this.signal});

  final int signal;

  @override
  State<OrbitConfetti> createState() => _OrbitConfettiState();
}

class _ConfettiPiece {
  _ConfettiPiece(this.xFrac, this.speed, this.wobble, this.phase, this.color);
  final double xFrac;
  final double speed;
  final double wobble;
  final double phase;
  final Color color;
}

class _OrbitConfettiState extends State<OrbitConfetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final List<_ConfettiPiece> _pieces = [];
  final _rng = math.Random(99);
  static const _colors = [
    Color(0xFFFF5A4E),
    Color(0xFF35C4DC),
    Color(0xFFB7F04A),
    Color(0xFFFFC94D),
    Color(0xFF9B7BFF),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
  }

  @override
  void didUpdateWidget(OrbitConfetti oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.signal != oldWidget.signal &&
        !MediaQuery.disableAnimationsOf(context)) {
      _pieces
        ..clear()
        ..addAll(
          List.generate(
            32,
            (i) => _ConfettiPiece(
              _rng.nextDouble(),
              0.65 + _rng.nextDouble() * 0.75,
              12 + _rng.nextDouble() * 24,
              _rng.nextDouble() * math.pi * 2,
              _colors[i % _colors.length],
            ),
          ),
        );
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (!_controller.isAnimating || _pieces.isEmpty) {
            return const SizedBox.shrink();
          }
          return CustomPaint(
            size: Size.infinite,
            painter: _ConfettiPainter(_pieces, _controller.value),
          );
        },
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t);

  final List<_ConfettiPiece> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final fade = (1.0 - (t - 0.7).clamp(0.0, 0.3) / 0.3).clamp(0.0, 1.0);
    for (final p in pieces) {
      final y = -20 + t * (size.height + 60) * p.speed;
      final x = p.xFrac * size.width + math.sin(t * 9 + p.phase) * p.wobble;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * 8 + p.phase);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-7, -3.5, 14, 7),
          const Radius.circular(3),
        ),
        Paint()..color = p.color.withValues(alpha: fade * 0.9),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) => t != oldDelegate.t;
}
