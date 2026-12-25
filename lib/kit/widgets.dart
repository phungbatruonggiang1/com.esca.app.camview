// Building blocks of the ESCA screens, one per element of the design canvas
// (.card, .k, .v, .app/.ic, .pill, .btn, the status bar, the level strip).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

/// Ends the application: each one is its own process started by
/// esca-appmanagerd, so leaving means exiting.
void leaveApp() => SystemNavigator.pop();

/// What the status bar shows. Fields left null are drawn as absent, never
/// as a made-up value.
class StatusBarData {
  const StatusBarData({
    this.link,
    this.linkUp = false,
    this.cloudUp,
    this.temperature,
    this.temperatureWarn = false,
    this.powerMode,
    this.notifications = 0,
  });

  final String? link;
  final bool linkUp;
  final bool? cloudUp;
  final String? temperature;
  final bool temperatureWarn;
  final String? powerMode;
  final int notifications;
}

/// The 40 px bar at the top of every screen.
class EscaStatusBar extends StatelessWidget {
  const EscaStatusBar({super.key, required this.app, this.data = const StatusBarData(), this.now});

  final String app;
  final StatusBarData data;

  /// Fixed time for screenshots; the live clock otherwise.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    final style = TextStyle(fontFamily: kEscaFontFamily, fontSize: 13, color: t.text2,
        fontFeatures: const [FontFeature.tabularFigures()]);
    Widget item(IconData icon, Color color, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(text, style: style),
        ]);
    return Container(
      height: 40,
      color: t.bar,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: DefaultTextStyle(
        style: style,
        child: Row(children: [
          Text('ESCA', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: t.text)),
          const SizedBox(width: 14),
          Text(app, style: TextStyle(fontSize: 13, color: t.muted)),
          const Spacer(),
          if (data.link != null) ...[
            item(Icons.lan_outlined, data.linkUp ? t.indicatorOk : t.indicatorWarn, data.link!),
            const SizedBox(width: 18),
          ],
          if (data.cloudUp != null) ...[
            item(Icons.cloud_outlined, data.cloudUp! ? t.indicatorOk : t.muted, 'Cloud'),
            const SizedBox(width: 18),
          ],
          if (data.temperature != null) ...[
            item(Icons.thermostat_outlined, data.temperatureWarn ? t.indicatorWarn : t.text2, data.temperature!),
            const SizedBox(width: 18),
          ],
          if (data.powerMode != null) ...[Text(data.powerMode!), const SizedBox(width: 18)],
          item(Icons.notifications_none, t.text2, '${data.notifications}'),
          const SizedBox(width: 18),
          _Clock(now: now, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: t.text)),
        ]),
      ),
    );
  }
}

class _Clock extends StatefulWidget {
  const _Clock({this.now, required this.style});

  final DateTime? now;
  final TextStyle style;

  @override
  State<_Clock> createState() => _ClockState();
}

String _hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

class _ClockState extends State<_Clock> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.now == null) {
      _timer = Timer.periodic(const Duration(seconds: 10), (_) => setState(() {}));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(_hhmm(widget.now ?? DateTime.now()), style: widget.style);
}

/// A large clock: the time, as on the Home screen.
class EscaBigClock extends StatelessWidget {
  const EscaBigClock({super.key, this.now});

  final DateTime? now;

  @override
  Widget build(BuildContext context) => _Clock(
        now: now,
        style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w700, height: 1.15,
            fontFeatures: [FontFeature.tabularFigures()]),
      );
}

/// `.card`: a rounded surface with a hairline border.
class EscaCard extends StatelessWidget {
  const EscaCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return Material(
      color: t.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: t.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// `.k`: a small upper-case label.
class EscaLabel extends StatelessWidget {
  const EscaLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(),
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.6, color: EscaTokens.of(context).muted));
}

/// `.v` with its caption: one measured value.
class EscaValue extends StatelessWidget {
  const EscaValue({super.key, required this.value, required this.caption});

  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 1.2,
          fontFeatures: [FontFeature.tabularFigures()])),
      Text(caption, style: TextStyle(fontSize: 13, color: t.muted)),
    ]);
  }
}

enum PillTone { ok, warn, critical, info }

/// `.pill`: a short state.
class EscaPill extends StatelessWidget {
  const EscaPill(this.text, {super.key, this.tone = PillTone.ok});

  final String text;
  final PillTone tone;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    final (bg, fg) = switch (tone) {
      PillTone.ok => (t.okbg, t.okt),
      PillTone.warn => (t.wabg, t.wat),
      PillTone.critical => (t.crbg, t.crt),
      PillTone.info => (t.blbg, t.blt),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
    );
  }
}

/// `.btn` and `.btn.g`.
class EscaButton extends StatelessWidget {
  const EscaButton(this.label, {super.key, this.onPressed, this.ghost = false, this.compact = false});

  final String label;
  final VoidCallback? onPressed;
  final bool ghost;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: ghost ? t.chip : t.primary,
        foregroundColor: ghost ? t.text : Colors.white,
        minimumSize: Size(0, compact ? 36 : 44),
        padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 18, vertical: compact ? 6 : 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontFamily: kEscaFontFamily, fontWeight: FontWeight.w600, fontSize: 14),
      ),
      child: Text(label),
    );
  }
}

/// `.app` with its `.ic`: an application on the Home grid.
class EscaAppTile extends StatelessWidget {
  const EscaAppTile({
    super.key,
    required this.label,
    required this.icon,
    required this.background,
    required this.iconColor,
    this.onTap,
    this.badge,
    this.size = 84,
  });

  final String label;
  final IconData icon;
  final Color background;
  final Color iconColor;
  final VoidCallback? onTap;

  /// A small state shown on the icon's corner, such as "running".
  final Widget? badge;
  final double size;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Stack(clipBehavior: Clip.none, children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(size * 22 / 84)),
            child: Icon(icon, size: size * 40 / 84, color: iconColor),
          ),
          if (badge != null) Positioned(right: -6, top: -6, child: badge!),
        ]),
        const SizedBox(height: 10),
        Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, height: 1.25)),
      ]),
    );
  }
}

/// The level strip under the status bar (L1 yellow, L2 orange, L3 red).
class EscaLevelStrip extends StatelessWidget {
  const EscaLevelStrip({super.key, required this.level, required this.message, this.onDetails});

  final int level;
  final String message;
  final VoidCallback? onDetails;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    final (bg, fg) = switch (level) {
      1 => (t.wabg, t.wat),
      2 => (t.l2bg, t.l2t),
      _ => (t.crbg, t.crt),
    };
    return Container(
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(children: [
        Expanded(child: Text('L$level · $message', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: fg))),
        if (onDetails != null)
          GestureDetector(onTap: onDetails, child: Text('Details',
              style: TextStyle(fontSize: 15, color: fg, decoration: TextDecoration.underline, decorationColor: fg))),
      ]),
    );
  }
}

/// A thin progress bar (splash screens, model loading).
class EscaProgress extends StatelessWidget {
  const EscaProgress({super.key, this.value, this.width = 420});

  final double? value;
  final double width;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return SizedBox(
      width: width,
      height: 8,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: LinearProgressIndicator(value: value, backgroundColor: t.chip, color: t.primary),
      ),
    );
  }
}
