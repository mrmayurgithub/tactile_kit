import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tactile_kit/tactile_kit.dart';

const _ink = Color(0xFF1A1E1B);
const _surface = Color(0xFF222723);
const _paper = Color(0xFFF3F0E8);
const _lime = Color(0xFFD6F780);
const _muted = Color(0xFFB3B9AF);
const _line = Color(0xFF3A4039);

void main() => runApp(const TactilePlaygroundApp());

/// A hands-on wallet and checkout showcase, built with tactile_kit.
class TactilePlaygroundApp extends StatefulWidget {
  const TactilePlaygroundApp({super.key});

  @override
  State<TactilePlaygroundApp> createState() => _TactilePlaygroundAppState();
}

class _TactilePlaygroundAppState extends State<TactilePlaygroundApp> {
  TactileConfig _config = const TactileConfig();

  @override
  Widget build(BuildContext context) => TactileScope(
        config: _config,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'tactile_kit • In good hands',
          theme: ThemeData(
            brightness: Brightness.dark,
            useMaterial3: true,
            scaffoldBackgroundColor: _ink,
            colorScheme: const ColorScheme.dark(
              primary: _lime,
              surface: _ink,
              onSurface: _paper,
            ),
            fontFamily: 'sans-serif',
          ),
          home: _Checkout(onConfig: (value) => setState(() => _config = value)),
        ),
      );
}

enum _Feel {
  crisp('Crisp', TactileFeel.crisp),
  snappy('Snappy', TactileFeel.snappy),
  soft('Soft', TactileFeel.soft),
  heavy('Heavy', TactileFeel.heavy);

  const _Feel(this.label, this.value);
  final String label;
  final TactileFeel value;
}

class _Checkout extends StatefulWidget {
  const _Checkout({required this.onConfig});
  final ValueChanged<TactileConfig> onConfig;

  @override
  State<_Checkout> createState() => _CheckoutState();
}

class _CheckoutState extends State<_Checkout>
    with SingleTickerProviderStateMixin {
  late final SpringDriver _amount =
      SpringDriver(vsync: this, initialValue: 470);
  int _tip = 20;
  bool _alternateCard = false;
  bool _decline = false;
  MorphState _state = MorphState.idle;
  String _hint = 'A little pressure. A little magic.';
  Timer? _paymentTimer;

  @override
  void dispose() {
    _paymentTimer?.cancel();
    _amount.dispose();
    super.dispose();
  }

  void _selectTip(int value) {
    if (_state != MorphState.idle) return;
    final config = TactileScope.read(context);
    setState(() => _tip = value);
    _amount.animateTo(
      (450 + value).toDouble(),
      spring: config.feel.morphSpring,
      snap: config.readReduceMotion(context),
    );
  }

  void _pay() {
    final decline = _decline;
    setState(() {
      _state = MorphState.loading;
      _hint = 'Connecting securely · Demo payment';
    });
    _paymentTimer?.cancel();
    _paymentTimer = Timer(const Duration(milliseconds: 1600), () {
      if (!mounted) return;
      setState(() {
        _state = decline ? MorphState.error : MorphState.success;
        _hint = decline
            ? 'No charge made. Tap to try again.'
            : 'Order #024 is yours. Enjoy the slow moments.';
      });
    });
  }

  void _reset() => setState(() {
        _state = MorphState.idle;
        _hint = 'A little pressure. A little magic.';
      });

  void _lab() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF222620),
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, updateSheet) {
          final config = TactileScope.of(context);
          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Expanded(
                        child: Text('Make it feel like you.',
                            style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -1))),
                    IconButton(
                        tooltip: 'Close lab',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded)),
                  ]),
                  const SizedBox(height: 4),
                  const Text('TACTILE LAB / 01',
                      style: TextStyle(
                          color: _lime, fontSize: 10, letterSpacing: 2)),
                  const SizedBox(height: 22),
                  Row(children: [
                    for (final feel in _Feel.values)
                      Expanded(
                          child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: _Keycap(
                            label: feel.label,
                            selected: config.feel == feel.value,
                            onTap: () => widget.onConfig(
                                TactileScope.read(context)
                                    .copyWith(feel: feel.value))),
                      )),
                  ]),
                  const SizedBox(height: 18),
                  _toggle(
                      'Haptics',
                      'Feel every detent',
                      config.hapticsEnabled,
                      (v) => widget.onConfig(TactileScope.read(context)
                          .copyWith(hapticsEnabled: v))),
                  _toggle(
                      'Procedural Micro-Audio',
                      'Tiny sounds. Zero audio assets.',
                      config.soundEnabled,
                      (v) => widget.onConfig(TactileScope.read(context)
                          .copyWith(soundEnabled: v))),
                  _toggle(
                      'Reduce Motion',
                      'Keep feedback, calm the movement',
                      config.resolveReduceMotion(context),
                      (v) => widget.onConfig(TactileScope.read(context)
                          .copyWith(reduceMotion: v))),
                  _toggle('Simulate Card Decline',
                      'Try the shake, then tap to retry', _decline, (v) {
                    setState(() => _decline = v);
                    updateSheet(() {});
                  }),
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Divider(color: _line, height: 1)),
                  const Text('HARDWARE CUE PAD',
                      style: TextStyle(
                          fontSize: 10, letterSpacing: 2, color: _muted)),
                  const SizedBox(height: 14),
                  Row(children: [
                    for (final cue in <(String, IconData, TactileEvent)>[
                      ('Tick', Icons.more_horiz, TactileEvent.tick),
                      ('Tap', Icons.touch_app_outlined, TactileEvent.tap),
                      ('Thud', Icons.radio_button_checked, TactileEvent.thud),
                      ('Confirm', Icons.check_rounded, TactileEvent.confirm),
                      ('Error', Icons.close_rounded, TactileEvent.error),
                    ])
                      Expanded(
                          child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: _Keycap(
                            label: cue.$1,
                            icon: cue.$2,
                            quiet: true,
                            onTap: () => unawaited(TactileScope.read(context)
                                .toFeedback()
                                .trigger(cue.$3))),
                      )),
                  ]),
                  const SizedBox(height: 18),
                  const Text('Best felt on a real device. Sound is opt-in.',
                      style: TextStyle(fontSize: 11, color: _muted)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _toggle(String label, String subtitle, bool value,
          ValueChanged<bool> onChanged) =>
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
        subtitle:
            Text(subtitle, style: const TextStyle(fontSize: 11, color: _muted)),
        value: value,
        onChanged: onChanged,
        activeTrackColor: _lime,
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? _ink : _paper,
        ),
      );

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent, systemNavigationBarColor: _ink),
        child: Scaffold(
          body: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF202521), _ink, Color(0xFF141715)],
                stops: [0.0, 0.45, 1.0],
              ),
            ),
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 6, 18, 8),
                    child: Row(children: [
                      Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                              color: _lime,
                              borderRadius: BorderRadius.circular(9)),
                          child: const Icon(Icons.waves_rounded,
                              size: 20, color: _ink)),
                      const SizedBox(width: 9),
                      const Text('tactile',
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -1)),
                      const Spacer(),
                      TactilePress(
                        semanticLabel: 'Open tactile lab',
                        onTap: _lab,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 13, vertical: 13),
                          decoration: BoxDecoration(
                              border: Border.all(color: _line),
                              borderRadius: BorderRadius.circular(30)),
                          child: const Row(children: [
                            Icon(Icons.tune_rounded, size: 16),
                            SizedBox(width: 7),
                            Text('LAB',
                                style: TextStyle(
                                    fontSize: 10,
                                    letterSpacing: 1.5,
                                    fontWeight: FontWeight.w600))
                          ]),
                        ),
                      ),
                    ]),
                  ),
                  Expanded(
                      child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 8, 22, 10),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                    child: Text('In good hands.',
                                        style: TextStyle(
                                            fontSize: 31,
                                            letterSpacing: -1.5,
                                            fontWeight: FontWeight.w500))),
                                Padding(
                                    padding: EdgeInsets.only(bottom: 5),
                                    child: Text('CHECKOUT / 024',
                                        style: TextStyle(
                                            fontSize: 9,
                                            letterSpacing: 1.2,
                                            color: _muted))),
                              ]),
                          const SizedBox(height: 12),
                          TactilePress(
                            enabled: _state == MorphState.idle,
                            semanticLabel: 'Switch payment card',
                            onTap: () => setState(
                                () => _alternateCard = !_alternateCard),
                            child: _WalletCard(alternate: _alternateCard),
                          ),
                          const SizedBox(height: 14),
                          _receipt(),
                          const SizedBox(height: 14),
                          const Row(children: [
                            Expanded(
                                child: Text('A little extra for the crew',
                                    style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500))),
                            Text('OPTIONAL',
                                style: TextStyle(
                                    fontSize: 9,
                                    letterSpacing: 1.5,
                                    color: _muted)),
                          ]),
                          const SizedBox(height: 12),
                          Row(children: [
                            for (final tip in [0, 20, 50, 100])
                              Expanded(
                                  child: Padding(
                                padding:
                                    EdgeInsets.only(right: tip == 100 ? 0 : 8),
                                child: _Keycap(
                                    label: tip == 0 ? 'No tip' : '+₹$tip',
                                    selected: tip == _tip,
                                    onTap: _state == MorphState.idle
                                        ? () => _selectTip(tip)
                                        : null),
                              )),
                          ]),
                        ]),
                  )),
                  _payment(),
                ]),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _receipt() => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: _paper, borderRadius: BorderRadius.circular(18)),
        child: DefaultTextStyle(
            style: const TextStyle(color: _ink),
            child: Column(children: [
              Row(children: [
                Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                        color: const Color(0xFFDFE2D4),
                        borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.local_cafe_outlined,
                        size: 20, color: _ink)),
                const SizedBox(width: 10),
                const Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('Kestrel',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -.5)),
                      SizedBox(height: 2),
                      Text('COFFEE ROASTERS',
                          style: TextStyle(fontSize: 8, letterSpacing: 1.8)),
                    ])),
                const Text('TAKEAWAY\n02 ITEMS',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                        fontSize: 8, height: 1.7, letterSpacing: 1.2)),
              ]),
              const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: _Perforation()),
              _orderLine('01', 'Flat white', '₹250'),
              const SizedBox(height: 7),
              _orderLine('01', 'Almond croissant', '₹200'),
              const SizedBox(height: 9),
              Row(children: [
                const Icon(Icons.schedule_rounded,
                    size: 12, color: Color(0xFF53604B)),
                const SizedBox(width: 5),
                const Expanded(
                    child: Text('Made fresh. Ready in 5–8 min.',
                        style:
                            TextStyle(fontSize: 10, color: Color(0xFF53604B)))),
                if (_tip > 0)
                  Text('Tip ₹$_tip',
                      style: const TextStyle(
                          fontSize: 10, color: Color(0xFF53604B))),
              ]),
            ])),
      );

  Widget _orderLine(String qty, String name, String amount) => Row(children: [
        Text(qty,
            style: const TextStyle(
                fontSize: 10,
                color: Color(0xFF62685E),
                fontFeatures: [FontFeature.tabularFigures()])),
        const SizedBox(width: 12),
        Expanded(
            child: Text(name,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w500))),
        Text(amount,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      ]);

  Widget _payment() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _line),
          ),
          child: Column(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              const Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('Total to pay',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w500)),
                    SizedBox(height: 2),
                    Text('INR · All taxes included',
                        style: TextStyle(fontSize: 10, color: _muted)),
                  ])),
              AnimatedBuilder(
                  animation: _amount.controller,
                  builder: (context, _) => Text(
                        '₹${_amount.value.round()}',
                        style: const TextStyle(
                            fontSize: 36,
                            height: 1.05,
                            letterSpacing: -1.8,
                            fontWeight: FontWeight.w500,
                            fontFeatures: [FontFeature.tabularFigures()]),
                      )),
            ]),
            const SizedBox(height: 14),
            SizedBox(
              height: 60,
              child: LayoutBuilder(
                  builder: (context, constraints) => Center(
                        child: MorphButton(
                          state: _state,
                          onTap: _state == MorphState.error
                              ? _pay
                              : _state == MorphState.success
                                  ? _reset
                                  : null,
                          semanticLabel: _state == MorphState.error
                              ? 'Card declined. Tap to retry'
                              : _state == MorphState.success
                                  ? 'Paid. Start a new order'
                                  : null,
                          decorationBuilder: (context, state) => BoxDecoration(
                            borderRadius: BorderRadius.circular(32),
                            color: state == MorphState.error
                                ? const Color(0xFFFFB8AA)
                                : _lime,
                          ),
                          builder: (context, state) => switch (state) {
                            MorphState.idle => SizedBox(
                                width: constraints.maxWidth,
                                height: 60,
                                child: HoldToConfirm(
                                  duration: const Duration(milliseconds: 1200),
                                  resetAfterConfirm: false,
                                  scaleWhileHolding: 1,
                                  acceleratingDetents: true,
                                  hapticSteps: 6,
                                  confirmFeedback: TactileEvent.none,
                                  semanticLabel: 'Hold to Pay ₹${450 + _tip}',
                                  onHoldStart: () => setState(() => _hint =
                                      'A little pressure. A little magic.'),
                                  onConfirmed: _pay,
                                  onShortTap: () => setState(() => _hint =
                                      'Press and hold for a moment to authorize.'),
                                  onCancel: () => setState(() => _hint =
                                      'Released early. Hold when you’re ready.'),
                                  builder: (context, progress, holding) {
                                    final label = holding
                                        ? 'Keep holding ${(progress * 100).round()}%'
                                        : 'Hold to Pay ₹${450 + _tip}';
                                    Widget content(Color color) => Center(
                                            child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                              Icon(
                                                  holding
                                                      ? Icons
                                                          .lock_outline_rounded
                                                      : Icons
                                                          .fingerprint_rounded,
                                                  size: 23,
                                                  color: color),
                                              const SizedBox(width: 9),
                                              Text(label,
                                                  style: TextStyle(
                                                      color: color,
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      letterSpacing: -.3,
                                                      fontFeatures: const [
                                                        FontFeature
                                                            .tabularFigures()
                                                      ])),
                                            ]));
                                    return ClipRRect(
                                        borderRadius: BorderRadius.circular(32),
                                        child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              const ColoredBox(
                                                  color: Color(0xFF30372A)),
                                              content(_lime),
                                              ClipRect(
                                                  clipper:
                                                      _FillClipper(progress),
                                                  child: Stack(
                                                      fit: StackFit.expand,
                                                      children: [
                                                        const ColoredBox(
                                                            color: _lime),
                                                        ExcludeSemantics(
                                                            child:
                                                                content(_ink))
                                                      ])),
                                            ]));
                                  },
                                )),
                            MorphState.loading => SizedBox.square(
                                dimension: 60,
                                child: Center(
                                    child: TactileScope.of(context)
                                            .resolveReduceMotion(context)
                                        ? const Icon(
                                            Icons.hourglass_top_rounded,
                                            color: _ink)
                                        : const SizedBox.square(
                                            dimension: 22,
                                            child: CircularProgressIndicator(
                                                color: _ink,
                                                strokeWidth: 2.5)))),
                            MorphState.success =>
                              _result(Icons.check_rounded, 'Paid'),
                            MorphState.error =>
                              _result(Icons.close_rounded, 'Card Declined'),
                          },
                        ),
                      ))),
          const SizedBox(height: 10),
          Semantics(
              liveRegion: true,
              child: Text(_hint,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 10, color: _muted))),
          const SizedBox(height: 9),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.lock_outline_rounded, size: 10, color: _muted),
            const SizedBox(width: 5),
            Flexible(
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                        _state == MorphState.success
                            ? 'TAP PAID TO REPLAY'
                            : 'DEMO CHECKOUT  ·  POWERED BY TACTILE_KIT',
                        style: const TextStyle(
                            fontSize: 8, letterSpacing: 1.2, color: _muted)))),
          ]),
        ]),
        ),
      );

  Widget _result(IconData icon, String label) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 18),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: _ink, size: 24),
          const SizedBox(width: 8),
          Text(label,
              style: const TextStyle(
                  color: _ink, fontSize: 16, fontWeight: FontWeight.w700))
        ]),
      );
}

class _Keycap extends StatelessWidget {
  const _Keycap(
      {required this.label,
      required this.onTap,
      this.selected = false,
      this.quiet = false,
      this.icon});
  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final bool quiet;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => TactilePress.builder(
        onTap: onTap,
        semanticLabel: label,
        pressFeedback: quiet ? TactileEvent.none : TactileEvent.tap,
        builder: (context, progress) {
          final p = progress.clamp(0.0, 1.0);
          final reduced = TactileScope.of(context).resolveReduceMotion(context);
          final depth = reduced ? 4.0 : 5 * (1 - p) + 1;
          final face = Color.lerp(selected ? _lime : const Color(0xFF41473E),
              selected ? const Color(0xFFBDDA72) : const Color(0xFF30362D), p)!;
          return Semantics(
              selected: selected,
              child: SizedBox(
                  height: icon == null ? 50 : 70,
                  child: Stack(children: [
                    Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        top: 5,
                        child: DecoratedBox(
                            decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFF758B44)
                              : const Color(0xFF090C08),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black
                                    .withValues(alpha: .25 * (1 - p)),
                                blurRadius: 7 * (1 - p),
                                offset: Offset(0, depth))
                          ],
                        ))),
                    Positioned(
                        left: 0,
                        right: 0,
                        top: 6 - depth,
                        bottom: depth,
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color.lerp(face, Colors.white, .07)!,
                                  face
                                ]),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: selected
                                    ? const Color(0xFFE4FFA9)
                                    : const Color(0xFF596052),
                                width: .7),
                          ),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            if (icon != null) ...[
                              Icon(icon, size: 20, color: _lime),
                              const SizedBox(height: 5)
                            ],
                            Text(label,
                                style: TextStyle(
                                    color: selected ? _ink : _paper,
                                    fontSize: icon == null ? 12 : 9,
                                    fontWeight: FontWeight.w600)),
                          ]),
                        )),
                  ])));
        },
      );
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({required this.alternate});
  final bool alternate;

  @override
  Widget build(BuildContext context) => Container(
        height: 152,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFD1D4C8), width: .7),
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: alternate
                  ? const [
                      Color(0xFFCBD6C0),
                      Color(0xFFA4B89B),
                      Color(0xFFDBE3D2)
                    ]
                  : const [
                      Color(0xFFE1E1D6),
                      Color(0xFFA5ADA1),
                      Color(0xFFD0D4C8),
                      Color(0xFF949E92)
                    ]),
          boxShadow: const [
            BoxShadow(
                color: Color(0x44000000), blurRadius: 18, offset: Offset(0, 8))
          ],
        ),
        child: CustomPaint(
            painter: const _MetalPainter(),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: DefaultTextStyle(
                  style: const TextStyle(color: _ink),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                              child: Text(
                                  alternate
                                      ? 'tactile / everyday'
                                      : 'tactile / personal',
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -.4))),
                          const Icon(Icons.check_circle_rounded,
                              size: 13, color: _ink),
                          const SizedBox(width: 4),
                          const Text('SELECTED',
                              style: TextStyle(
                                  fontSize: 8,
                                  letterSpacing: 1.1,
                                  fontWeight: FontWeight.w600)),
                        ]),
                        const SizedBox(height: 12),
                        Row(children: [
                          CustomPaint(
                              size: const Size(32, 25),
                              painter: _ChipPainter()),
                          const SizedBox(width: 10),
                          Transform.rotate(
                              angle: math.pi / 2,
                              child: const Icon(Icons.wifi_rounded,
                                  size: 21, color: Color(0xFF4C584A))),
                          const Spacer(),
                          const Text('DEBIT',
                              style: TextStyle(
                                  fontSize: 8,
                                  letterSpacing: 2,
                                  color: Color(0xFF46513F))),
                        ]),
                        const Spacer(),
                        Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(
                                        alternate
                                            ? '••••  ••••  ••••  8080'
                                            : '••••  ••••  ••••  4242',
                                        maxLines: 1,
                                        softWrap: false,
                                        style: const TextStyle(
                                            fontSize: 16,
                                            letterSpacing: 1.5,
                                            fontFeatures: [
                                              FontFeature.tabularFigures()
                                            ])),
                                    const SizedBox(height: 6),
                                    const Text('GOOD THINGS, WITH A TOUCH.',
                                        style: TextStyle(
                                            fontSize: 7, letterSpacing: 1.5)),
                                  ])),
                              const Text('NOVA',
                                  style: TextStyle(
                                      fontSize: 23,
                                      fontStyle: FontStyle.italic,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -1)),
                            ]),
                      ])),
            )),
      );
}

class _MetalPainter extends CustomPainter {
  const _MetalPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x0DFFFFFF)
      ..strokeWidth = .5;
    for (double y = 0; y < size.height; y += 2) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    final bounds = Offset.zero & size;
    canvas.drawRect(
        bounds,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment(-1, -1),
            end: Alignment(1, .6),
            colors: [
              Color(0x00FFFFFF),
              Color(0x00FFFFFF),
              Color(0x66FFFFFF),
              Color(0x00FFFFFF),
              Color(0x00FFFFFF)
            ],
            stops: [0, .32, .43, .56, 1],
          ).createShader(bounds));
    final rings = Paint()
      ..color = const Color(0x16404E38)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7;
    for (double radius = 48; radius < 210; radius += 13) {
      canvas.drawCircle(
          Offset(size.width * .77, size.height * .48), radius, rings);
    }
  }

  @override
  bool shouldRepaint(_MetalPainter oldDelegate) => false;
}

class _ChipPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect =
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(5));
    canvas.drawRRect(rect, Paint()..color = const Color(0xFFC6BB91));
    final stroke = Paint()
      ..color = const Color(0xFF7F795F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7;
    canvas.drawRRect(rect, stroke);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(10, 5, 12, 15), const Radius.circular(3)),
        stroke);
    for (final y in [8.0, 17.0]) {
      canvas.drawLine(Offset(0, y), Offset(10, y), stroke);
      canvas.drawLine(Offset(22, y), Offset(32, y), stroke);
    }
    canvas.drawLine(const Offset(16, 0), const Offset(16, 5), stroke);
    canvas.drawLine(const Offset(16, 20), const Offset(16, 25), stroke);
  }

  @override
  bool shouldRepaint(_ChipPainter oldDelegate) => false;
}

class _Perforation extends StatelessWidget {
  const _Perforation();
  @override
  Widget build(BuildContext context) => LayoutBuilder(
      builder: (context, constraints) => Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(
                (constraints.maxWidth / 7).floor(),
                (_) => Container(
                    width: 3, height: 1, color: const Color(0xFFB8BEAF))),
          ));
}

class _FillClipper extends CustomClipper<Rect> {
  const _FillClipper(this.progress);
  final double progress;
  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * progress.clamp(0.0, 1.0), size.height);
  @override
  bool shouldReclip(_FillClipper oldClipper) => progress != oldClipper.progress;
}
