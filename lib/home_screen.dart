import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'dice/die_renderer.dart';
import 'dice/geometry.dart';
import 'dice/roll.dart';
import 'feedback/roll_feedback.dart';
import 'settings.dart';
import 'widgets/die_picker_sheet.dart';
import 'widgets/dice_count.dart';
import 'widgets/felt_background.dart';
import 'widgets/roll_mode_selector.dart';
import 'widgets/web_toolbar.dart';

const _gold = Color(0xFFE8B84E);
const _red = Color(0xFFE24B4A);

const _rollMs = 1200;

/// Landings before the last one, with how hard each is. The last landing is
/// the end of the animation, where the dice settle.
final _impacts = [
  (ms: DieRoll.landings[0] * _rollMs, strength: 1.0),
  (ms: DieRoll.landings[1] * _rollMs, strength: 0.6),
];

/// Phones play audio ~100+ ms after it is started, so sounds are started this
/// much early to land with the impact on screen. Haptics have no such lag.
const _soundLeadMs = 120;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.settings, required this.feedback});

  final AppSettings settings;
  final RollFeedback feedback;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _roll =
      AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: _rollMs),
          value: 1,
        )
        ..addListener(_onRollTick)
        ..addStatusListener(_onRollStatus);

  late DieType _type = widget.settings.dieType;
  int _count = 1;
  RollMode _mode = RollMode.normal;
  late List<DieRoll> _dice = _cleanTable();
  bool _hasResult = false;
  Crit _crit = Crit.none;
  double _lastMs = _rollMs.toDouble();

  bool get _rolling => _roll.isAnimating;

  @override
  void dispose() {
    _roll.dispose();
    super.dispose();
  }

  /// One die per roll in the current mode, each showing its maximum.
  List<DieRoll> _cleanTable() {
    final geometry = DieGeometry.of(_type);
    final count = _count * _mode.groupSize;
    return [for (var i = 0; i < count; i++) DieRoll.resting(geometry, _type.sides)];
  }

  void _resetTable() {
    _dice = _cleanTable();
    _hasResult = false;
    _roll.value = 1;
  }

  void _setDieType(DieType type) {
    widget.settings.dieType = type;
    setState(() {
      _type = type;
      _resetTable();
    });
  }

  void _setCount(int count) {
    if (_rolling || count == _count) return;
    setState(() {
      _count = count;
      _resetTable();
    });
  }

  void _setMode(RollMode mode) {
    if (_rolling || mode == _mode) return;
    setState(() {
      _mode = mode;
      _resetTable();
    });
  }

  void _rollDice() {
    if (_rolling) return;
    final geometry = DieGeometry.of(_type);
    setState(() {
      _dice = [for (var i = 0; i < _dice.length; i++) DieRoll.random(geometry)];
      _hasResult = true;
      _crit = _critOf(_dice);
    });
    widget.feedback.rollStarted();
    _lastMs = 0;
    _roll.forward(from: 0);
  }

  void _onRollTick() {
    final now = _roll.value * _rollMs;
    final before = _lastMs;
    bool reached(double at) => before < at && now >= at;
    final feedback = widget.feedback;
    for (final i in _impacts) {
      if (reached(i.ms - _soundLeadMs)) feedback.knockSound(i.strength);
      if (reached(i.ms)) feedback.knockHaptic();
    }
    if (reached(_rollMs - _soundLeadMs.toDouble())) feedback.settleSound(_crit);
    _lastMs = now;
  }

  void _onRollStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _hasResult) {
      widget.feedback.settleHaptic(_crit);
      setState(() {});
    }
  }

  /// Crit of the counted die (d20 only). Counted dice that tie share a value.
  Crit _critOf(List<DieRoll> dice) {
    if (_count > 1 || _type != DieType.d20) return Crit.none;
    final value = dice[countedDice(dice, _mode).first].value;
    return switch (value) {
      20 => Crit.success,
      1 => Crit.fail,
      _ => Crit.none,
    };
  }

  Future<void> _openSettings() async {
    if (_rolling) return;
    final picked = await showDiePicker(context, widget.settings);
    if (picked == null || picked == _type) return;
    _setDieType(picked);
  }

  /// Screen centers and radius for the dice currently shown.
  ({List<Offset> centers, double radius}) _layout(Size size) {
    final safe = MediaQuery.paddingOf(context);
    final top = safe.top + 72;
    final available = math.max(1.0, size.height - top - safe.bottom - (_count > 1 ? 204 : 154));
    final center = Offset(size.width / 2, top + available / 2);
    if (_count > 1) {
      // Choose the grid that leaves the largest readable faces. Center the last row.
      final paired = _mode.groupSize == 2;
      final aspect = paired ? 2.15 : 1.0;
      var columns = 1;
      var cell = 0.0;
      for (var n = 1; n <= _count; n++) {
        final candidate = math.min(size.width / (n * aspect), available / (_count / n).ceil());
        if (candidate > cell) {
          cell = candidate;
          columns = n;
        }
      }
      final rows = (_count / columns).ceil();
      final centers = <Offset>[];
      for (var i = 0; i < _count; i++) {
        final row = i ~/ columns;
        final width = math.min(columns, _count - row * columns);
        final anchor =
            center + Offset((i % columns - (width - 1) / 2) * cell * aspect, (row - (rows - 1) / 2) * cell);
        if (paired) {
          final dx = Offset(cell * 0.445, 0);
          centers.addAll([anchor - dx, anchor + dx]);
        } else {
          centers.add(anchor);
        }
      }
      return (centers: centers, radius: cell * 0.41);
    }
    final single = (size.width * 0.34).clamp(0.0, available * 0.44);
    if (_dice.length == 1) {
      return (centers: [center], radius: single);
    }
    if (kIsWeb) {
      // As big as the single die whenever two fit side by side (desktop);
      // narrow screens shrink them just enough to fit.
      final radius = math.min(single, size.width / 4.6);
      final dx = radius * 1.2;
      return (centers: [center - Offset(dx, 0), center + Offset(dx, 0)], radius: radius);
    }
    final dx = size.width * 0.24;
    return (
      centers: [center - Offset(dx, 0), center + Offset(dx, 0)],
      radius: (size.width * 0.2).clamp(0, available * 0.4),
    );
  }

  void _onTapUp(TapUpDetails details, Size size) {
    // On the web a tap anywhere on the table rolls; the controls on top
    // take their own taps first.
    if (kIsWeb) return _rollDice();
    final layout = _layout(size);
    final hit = layout.centers.any((c) => (details.localPosition - c).distance <= layout.radius * 1.25);
    if (hit) _rollDice();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          const Positioned.fill(child: FeltBackground()),
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = constraints.biggest;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _onTapUp(d, size),
                  child: AnimatedBuilder(
                    // Settings too: picking a skin repaints the dice behind the open sheet.
                    animation: Listenable.merge([_roll, widget.settings]),
                    builder: (context, _) =>
                        CustomPaint(size: size, painter: DiceScenePainter(_visuals(size))),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                child: ConstrainedBox(
                  // Phone-width on desktop browsers instead of stretching edge to edge.
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_count > 1)
                        SizedBox(
                          height: 56,
                          child: _hasResult && !_rolling
                              ? _Total(
                                  values: winnerIndices(_dice, _mode).map((i) => _dice[i].value).toList(),
                                )
                              : Center(
                                  child: Text(
                                    _rolling ? 'Rolling…' : 'Tap a die to roll',
                                    style: const TextStyle(color: Colors.white70),
                                  ),
                                ),
                        ),
                      RollModeSelector(mode: _mode, onChanged: _setMode),
                      const SizedBox(height: 10),
                      DiceCount(count: _count, type: _type, onChanged: _rolling ? null : _setCount),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Last, so an open drop-down and its dimming cover everything else.
          if (kIsWeb)
            Positioned.fill(
              child: WebToolbar(
                settings: widget.settings,
                busy: () => _rolling,
                onPickDie: (type) {
                  if (type != _type) _setDieType(type);
                },
              ),
            )
          else
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: IconButton(
                    onPressed: _openSettings,
                    tooltip: 'Settings',
                    iconSize: 30,
                    color: const Color(0xFFD9CDEA),
                    icon: const Icon(Icons.settings_outlined),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<DieVisual> _visuals(Size size) {
    final t = _roll.value;
    final settled = !_rolling;
    final layout = _layout(size);
    final counted = countedDice(_dice, _mode);
    return [
      for (var i = 0; i < _dice.length; i++)
        DieVisual(
          geometry: _dice[i].geometry,
          skin: widget.settings.skin,
          rotation: _dice[i].rotationAt(t),
          center: layout.centers[i] + _dice[i].offsetAt(t) * layout.radius,
          radius: layout.radius,
          lift: _dice[i].liftAt(t),
          opacity: settled && !counted.contains(i) ? 0.35 : 1,
          glow: settled && _hasResult && counted.contains(i) ? _critGlow(_dice[i]) : null,
        ),
    ];
  }

  Color? _critGlow(DieRoll die) {
    if (_type != DieType.d20) return null;
    return switch (die.value) {
      20 => _gold,
      1 => _red,
      _ => null,
    };
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.values});
  final List<int> values;

  @override
  Widget build(BuildContext context) {
    final total = values.reduce((a, b) => a + b);
    return Semantics(
      liveRegion: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text(values.join(' + '), style: const TextStyle(fontSize: 17, color: Colors.white)),
            ),
          ),
          Text(
            ' = $total',
            style: const TextStyle(fontSize: 28, color: _gold, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

class DiceScenePainter extends CustomPainter {
  DiceScenePainter(this.dice);

  final List<DieVisual> dice;

  @override
  void paint(Canvas canvas, Size size) {
    for (final d in dice) {
      DieRenderer.paintGlow(canvas, d);
    }
    for (final d in dice) {
      DieRenderer.paintShadow(canvas, d);
    }
    for (final d in dice) {
      DieRenderer.paintDie(canvas, d);
    }
  }

  @override
  bool shouldRepaint(DiceScenePainter oldDelegate) => true;
}
