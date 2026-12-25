// Transitions and loading (design board 9): the spinner (.sp), skeletons
// (.sk), the app launch splash (T2), the reconnecting banner (T6), a button
// busy with its action (T7) and the first-run model preparation (T4).
//
// Rules from the design: under 300 ms show nothing; up to 2 s a spinner or a
// skeleton; an app splash for at least 400 ms; a progress bar with what is
// happening when it is longer and its length is known; a lost service keeps
// its values, greyed with their time, and disables the controls.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';
import 'widgets.dart';

/// Whether animations should run: off in tests (`ESCA_REDUCED_MOTION`) and
/// when the platform asks for reduced motion.
bool escaAnimate(BuildContext context) => !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);

/// `.sp`: a ring with its top in the primary colour, turning.
class EscaSpinner extends StatefulWidget {
  const EscaSpinner({super.key, this.size = 22, this.stroke = 3});

  final double size;
  final double stroke;

  @override
  State<EscaSpinner> createState() => _EscaSpinnerState();
}

class _EscaSpinnerState extends State<EscaSpinner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (escaAnimate(context)) {
      _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(painter: _RingPainter(_c.value, t.line2, t.primary, widget.stroke)),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.turn, this.track, this.head, this.stroke);

  final double turn;
  final Color track, head;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(r, 0, math.pi * 2, false, p..color = track);
    canvas.drawArc(r, -math.pi / 2 + turn * math.pi * 2 - math.pi / 4, math.pi / 2, false, p..color = head);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.turn != turn || old.head != head;
}

/// `.sk`: a placeholder block while content loads.
class EscaSkeleton extends StatefulWidget {
  const EscaSkeleton({super.key, this.width, this.height = 16, this.radius = 10});

  final double? width;
  final double height;
  final double radius;

  @override
  State<EscaSkeleton> createState() => _EscaSkeletonState();
}

class _EscaSkeletonState extends State<EscaSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400), lowerBound: 0.55, upperBound: 1);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (escaAnimate(context)) {
      _c.repeat(reverse: true);
    } else {
      _c.value = 0.55;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return FadeTransition(
      opacity: _c,
      child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(color: t.tile, borderRadius: BorderRadius.circular(widget.radius))),
    );
  }
}

/// T2: the app's icon, its name and one line saying what it waits for.
class EscaAppSplash extends StatelessWidget {
  const EscaAppSplash({super.key, required this.title, required this.icon, required this.waitingFor, this.iconBackground, this.iconColor});

  final String title;
  final IconData icon;
  final String waitingFor;
  final Color? iconBackground, iconColor;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return ColoredBox(
      color: t.screen,
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(color: iconBackground ?? t.tblue, borderRadius: BorderRadius.circular(26)),
            child: Icon(icon, size: 46, color: iconColor ?? t.blue2),
          ),
          const SizedBox(height: 20),
          Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          Row(mainAxisSize: MainAxisSize.min, children: [
            const EscaSpinner(size: 18, stroke: 2.5),
            const SizedBox(width: 10),
            Text(waitingFor, style: TextStyle(fontSize: 14, color: t.muted)),
          ]),
        ]),
      ),
    );
  }
}

/// Shows [splash] until [ready] completes, for at least [minimum] so it does
/// not flash (T2).
class EscaSplashGate extends StatefulWidget {
  const EscaSplashGate({super.key, required this.ready, required this.splash, required this.child, this.minimum = const Duration(milliseconds: 400)});

  final Future<void> ready;
  final Widget splash;
  final Widget child;
  final Duration minimum;

  @override
  State<EscaSplashGate> createState() => _EscaSplashGateState();
}

class _EscaSplashGateState extends State<EscaSplashGate> {
  bool _done = false;

  @override
  void initState() {
    super.initState();
    Future.wait([widget.ready.catchError((_) {}), Future<void>.delayed(widget.minimum)]).then((_) {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
      duration: const Duration(milliseconds: 150), child: _done ? widget.child : KeyedSubtree(key: const ValueKey('splash'), child: widget.splash));
}

/// T6: a service has gone; its values below are stale.
class EscaReconnectBanner extends StatelessWidget {
  const EscaReconnectBanner({super.key, required this.service, this.attempt, this.onRetry, this.failed = false});

  /// "the device service"
  final String service;
  final int? attempt;
  final VoidCallback? onRetry;

  /// After 30 s it becomes an error.
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    final fg = failed ? t.crt : t.wat;
    return Container(
      color: failed ? t.crbg : t.wabg,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(children: [
        if (!failed) ...[const EscaSpinner(size: 16, stroke: 2.5), const SizedBox(width: 12)],
        Expanded(
          child: Text(
            failed
                ? 'Cannot reach $service · values below may be stale · see Settings › Logs'
                : 'Reconnecting to $service${attempt == null ? '' : ' · attempt $attempt'} · values below may be stale',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: fg),
          ),
        ),
        if (onRetry != null) EscaButton('Retry now', ghost: true, compact: true, onPressed: onRetry),
      ]),
    );
  }
}

/// T7: a button busy with its action keeps its width and shows a spinner.
class EscaBusyButton extends StatelessWidget {
  const EscaBusyButton({super.key, required this.label, required this.busyLabel, required this.busy, this.onPressed, this.ghost = false, this.danger = false});

  final String label, busyLabel;
  final bool busy;
  final bool ghost, danger;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    final bg = danger ? const Color(0xFFF06A55) : (ghost ? t.chip : t.primary);
    final fg = danger ? const Color(0xFF1A0B08) : (ghost ? t.text : Colors.white);
    return FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: bg,
        disabledBackgroundColor: bg.withValues(alpha: busy ? 0.85 : 0.45),
        foregroundColor: fg,
        disabledForegroundColor: fg,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontFamily: kEscaFontFamily, fontWeight: FontWeight.w600, fontSize: 14),
      ),
      child: busy
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(width: 16, height: 16, child: EscaSpinner(size: 16, stroke: 2.5)),
              const SizedBox(width: 10),
              Text(busyLabel),
            ])
          : Text(label),
    );
  }
}

/// `.btn.r`: the red action (stop, shut down).
class EscaDangerButton extends StatelessWidget {
  const EscaDangerButton(this.label, {super.key, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) =>
      EscaBusyButton(label: label, busyLabel: label, busy: false, danger: true, onPressed: onPressed);
}

/// T4: a model is being prepared for this GPU the first time it runs.
class EscaModelPreparing extends StatelessWidget {
  const EscaModelPreparing({super.key, required this.model, required this.fraction, required this.step, this.timeLeft, this.onCpu});

  final String model;
  final double fraction;

  /// "Step 2 of 3 · building engine"
  final String step;
  final String? timeLeft;
  final VoidCallback? onCpu;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return SizedBox(
      width: 560,
      child: EscaCard(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            const EscaSpinner(size: 26),
            const SizedBox(width: 14),
            Expanded(child: Text('Optimizing $model for this GPU', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 12),
          Text('TensorRT builds an engine the first time a model runs on this board. It is saved, so next time the model starts in seconds.',
              style: TextStyle(fontSize: 14, color: t.muted)),
          const SizedBox(height: 16),
          EscaProgress(value: fraction, width: double.infinity),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text(step, style: TextStyle(fontSize: 13, color: t.text2))),
            if (timeLeft != null) Text(timeLeft!, style: TextStyle(fontSize: 13, color: t.muted)),
          ]),
          if (onCpu != null) ...[
            const SizedBox(height: 16),
            EscaButton('Run on CPU meanwhile', ghost: true, onPressed: onCpu),
          ],
        ]),
      ),
    );
  }
}

/// Retries a connection with a growing delay, and says how it is going, for
/// the reconnecting banner.
class EscaReconnector {
  EscaReconnector(this.connect, {this.onChange});

  final Future<bool> Function() connect;
  final VoidCallback? onChange;

  int attempt = 0;
  bool connected = false;
  DateTime? lostAt;
  Timer? _timer;

  /// More than 30 s without the service: the banner becomes an error.
  bool get failed => !connected && lostAt != null && DateTime.now().difference(lostAt!) > const Duration(seconds: 30);

  void lost() {
    if (!connected && lostAt != null) return;
    connected = false;
    lostAt = DateTime.now();
    attempt = 0;
    onChange?.call();
    _schedule();
  }

  Future<void> retryNow() async {
    _timer?.cancel();
    await _try();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(Duration(seconds: math.min(10, 1 << math.min(attempt, 4))), _try);
  }

  Future<void> _try() async {
    attempt++;
    onChange?.call();
    bool ok;
    try {
      ok = await connect();
    } catch (_) {
      ok = false;
    }
    if (ok) {
      connected = true;
      lostAt = null;
      attempt = 0;
      onChange?.call();
    } else {
      _schedule();
    }
  }

  void dispose() => _timer?.cancel();
}
