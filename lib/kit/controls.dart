// More building blocks of the design canvas: the tab bar (.tabs/.tb), the
// side rail (.rail/.ri), list rows (.li), switches (.sw), fields (.lbl/.in),
// options (.opt), quick tiles (.tile), stat cards, charts and the camera
// area with its boxes (.cam/.bx).

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';
import 'widgets.dart';

/// `.tabs`: the app's name, then its tabs, under the status bar.
class EscaTabBar extends StatelessWidget {
  const EscaTabBar({super.key, required this.title, required this.tabs, required this.selected, this.onSelect, this.trailing});

  final String title;
  final List<String> tabs;
  final int selected;
  final ValueChanged<int>? onSelect;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(color: t.rail, border: Border(bottom: BorderSide(color: t.chip))),
      child: Row(children: [
        Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(width: 18),
        for (var i = 0; i < tabs.length; i++) ...[
          EscaTab(tabs[i], on: i == selected, onTap: onSelect == null ? null : () => onSelect!(i)),
          const SizedBox(width: 4),
        ],
        const Spacer(),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// `.tb`: one tab; also used for filter chips in a row.
class EscaTab extends StatelessWidget {
  const EscaTab(this.label, {super.key, this.on = false, this.onTap});

  final String label;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(color: on ? t.chip : null, borderRadius: BorderRadius.circular(8)),
        child: Text(label,
            style: TextStyle(fontSize: 14, color: on ? t.selectedText : t.text3, fontWeight: on ? FontWeight.w600 : FontWeight.w400)),
      ),
    );
  }
}

/// `.rail`: a settings-style side navigation.
class EscaRail extends StatelessWidget {
  const EscaRail({super.key, required this.title, required this.items, required this.selected, this.onSelect, this.width = 230, this.footer});

  final String title;
  final List<String> items;
  final int selected;
  final ValueChanged<int>? onSelect;
  final double width;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return Container(
      width: width,
      color: t.rail,
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 14),
          child: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        ),
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: InkWell(
              onTap: onSelect == null ? null : () => onSelect!(i),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(color: i == selected ? t.chip : null, borderRadius: BorderRadius.circular(8)),
                child: Text(items[i],
                    style: TextStyle(
                        fontSize: 14,
                        color: i == selected ? t.selectedText : t.text3,
                        fontWeight: i == selected ? FontWeight.w600 : FontWeight.w400)),
              ),
            ),
          ),
        const Spacer(),
        if (footer != null) footer!,
      ]),
    );
  }
}

/// `.li`: a row with a label on the left and a value or control on the right.
class EscaRow extends StatelessWidget {
  const EscaRow({super.key, required this.label, this.value, this.trailing, this.sub, this.last = false, this.onTap, this.dense = false});

  final String label;
  final String? value;
  final Widget? trailing;
  final String? sub;
  final bool last;
  final bool dense;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    Widget row = Container(
      padding: EdgeInsets.symmetric(horizontal: 2, vertical: dense ? 10 : 12),
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: t.line))),
      child: Row(children: [
        Expanded(
          child: sub == null
              ? Text(label, style: const TextStyle(fontSize: 14))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(sub!, style: TextStyle(fontSize: 13, color: t.muted)),
                ]),
        ),
        const SizedBox(width: 12),
        if (value != null) Text(value!, style: TextStyle(fontSize: 14, color: t.text2, fontFeatures: const [FontFeature.tabularFigures()])),
        if (trailing != null) trailing!,
      ]),
    );
    if (onTap != null) row = InkWell(onTap: onTap, child: row);
    return row;
  }
}

/// `.sw`: an on/off switch, 46 × 26.
class EscaSwitch extends StatelessWidget {
  const EscaSwitch({super.key, required this.value, this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return Semantics(
      toggled: value,
      child: GestureDetector(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 46,
          height: 26,
          padding: const EdgeInsets.all(3),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(
              color: onChanged == null ? t.line2 : (value ? t.primary : t.line2), borderRadius: BorderRadius.circular(999)),
          child: Container(
              width: 20, height: 20, decoration: BoxDecoration(shape: BoxShape.circle, color: value ? Colors.white : t.muted)),
        ),
      ),
    );
  }
}

/// `.lbl` with its `.in`: a labelled text field.
class EscaField extends StatelessWidget {
  const EscaField({super.key, required this.label, this.controller, this.value, this.hint, this.obscure = false, this.onChanged, this.enabled = true, this.keyboardType, this.width});

  final String label;
  final TextEditingController? controller;
  final String? value;
  final String? hint;
  final bool obscure;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboardType;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    final field = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(label, style: TextStyle(fontSize: 13, color: t.muted)),
      const SizedBox(height: 6),
      TextFormField(
        controller: controller,
        initialValue: controller == null ? value : null,
        obscureText: obscure,
        enabled: enabled,
        onChanged: onChanged,
        keyboardType: keyboardType,
        style: TextStyle(fontSize: 14, color: t.text),
        decoration: InputDecoration(
          isDense: true,
          hintText: hint,
          hintStyle: TextStyle(color: t.muted),
          filled: true,
          fillColor: t.screen,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: t.line2)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: t.line2)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: t.primary)),
        ),
      ),
    ]);
    return width == null ? field : SizedBox(width: width, child: field);
  }
}

/// A radio choice as on the setup screens: a dot and a label.
class EscaRadio<T> extends StatelessWidget {
  const EscaRadio({super.key, required this.value, required this.group, required this.label, this.onChanged});

  final T value;
  final T group;
  final String label;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    final on = value == group;
    return InkWell(
      onTap: onChanged == null ? null : () => onChanged!(value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? t.primary : t.line3, width: 2)),
            alignment: Alignment.center,
            child: on ? Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: t.primary)) : null,
          ),
          const SizedBox(width: 10),
          Flexible(child: Text(label, style: const TextStyle(fontSize: 14))),
        ]),
      ),
    );
  }
}

/// A check box with its label (the layer toggles on ADAS Live view).
class EscaCheck extends StatelessWidget {
  const EscaCheck({super.key, required this.value, required this.label, this.onChanged});

  final bool value;
  final String label;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return InkWell(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
                color: value ? t.primary : null,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: value ? t.primary : t.line3, width: 2)),
            child: value ? const Icon(Icons.check, size: 13, color: Colors.white) : null,
          ),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(fontSize: 14)),
        ]),
      ),
    );
  }
}

/// `.opt`: a selectable card with a title and a description.
class EscaOption extends StatelessWidget {
  const EscaOption({super.key, required this.title, this.subtitle, this.on = false, this.onTap, this.teal = false});

  final String title;
  final String? subtitle;
  final bool on;
  final bool teal;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    final edge = teal ? t.boxObject : t.primary;
    return Material(
      color: on ? (teal ? t.selteal : t.sel) : t.card,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(teal ? 14 : 12), side: BorderSide(color: on ? edge : t.line, width: on ? 2 : 1)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.all(teal ? 16 : 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle!, style: TextStyle(fontSize: 13, color: t.muted)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// `.tile`: a quick-settings tile; blue when on.
class EscaQuickTile extends StatelessWidget {
  const EscaQuickTile({super.key, required this.label, this.value, this.on = false, this.onTap, this.icon});

  final String label;
  final String? value;
  final bool on;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return Material(
      color: on ? t.tblue : t.tile,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              if (icon != null) ...[Icon(icon, size: 16, color: on ? t.selt : t.text2), const SizedBox(width: 8)],
              Flexible(
                  child: Text(label,
                      maxLines: 2, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: on ? t.selt : t.text))),
            ]),
            if (value != null) ...[
              const SizedBox(height: 6),
              Text(value!, style: TextStyle(fontSize: 13, color: on ? t.selt : t.muted)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// A card with a label, a big value and a caption (`.card` > `.k` `.v` `.s`).
class EscaStat extends StatelessWidget {
  const EscaStat({super.key, required this.label, required this.value, this.caption, this.tone, this.size = 26, this.trailing});

  final String label;
  final String value;
  final String? caption;
  final PillTone? tone;
  final double size;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    final color = switch (tone) {
      PillTone.warn => t.wat,
      PillTone.critical => t.crt,
      PillTone.ok => t.okt,
      PillTone.info => t.blt,
      null => t.text,
    };
    return EscaCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [Expanded(child: EscaLabel(label)), if (trailing != null) trailing!]),
        const SizedBox(height: 6),
        Text(value,
            style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: color, fontFeatures: const [FontFeature.tabularFigures()])),
        if (caption != null) ...[
          const SizedBox(height: 4),
          Text(caption!, style: TextStyle(fontSize: 13, color: t.muted)),
        ],
      ]),
    );
  }
}

/// A card's bold heading (`.card > b`).
class EscaCardTitle extends StatelessWidget {
  const EscaCardTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          if (trailing != null) trailing!,
        ]),
      );
}

/// `.s`: a muted line of explanation.
class EscaNote extends StatelessWidget {
  const EscaNote(this.text, {super.key, this.size = 13});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Text(text, style: TextStyle(fontSize: size, color: EscaTokens.of(context).muted));
}

/// A history line chart with an optional threshold line, as on Anomaly
/// Detection and the health pages. Points are (seconds, value).
class EscaLineChart extends StatelessWidget {
  const EscaLineChart({
    super.key,
    required this.points,
    this.threshold,
    this.min,
    this.max,
    this.height = 160,
    this.color,
    this.label,
    this.marks = const [],
  });

  final List<(double, double)> points;
  final double? threshold;
  final double? min, max;
  final double height;
  final Color? color;

  /// A caption at the top left, such as "Score, last 10 min".
  final String? label;

  /// Points to mark with a dot (over the threshold, say).
  final List<(double, double)> marks;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return SizedBox(
      height: height,
      child: CustomPaint(
        painter: _LinePainter(points, threshold, min, max, color ?? t.primary, t.line, t.wat, t.crt, marks),
        child: label == null
            ? const SizedBox.expand()
            : Align(alignment: Alignment.topLeft, child: Text(label!, style: TextStyle(fontSize: 12, color: t.muted))),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.points, this.threshold, this.min, this.max, this.color, this.grid, this.thresholdColor, this.markColor, this.marks);

  final List<(double, double)> points;
  final double? threshold, min, max;
  final Color color, grid, thresholdColor, markColor;
  final List<(double, double)> marks;

  @override
  void paint(Canvas canvas, Size size) {
    final g = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), g);
    }
    if (points.isEmpty) return;
    final xs = points.map((p) => p.$1);
    final ys = points.map((p) => p.$2);
    final x0 = xs.reduce(math.min), x1 = xs.reduce(math.max);
    var y0 = min ?? ys.reduce(math.min), y1 = max ?? ys.reduce(math.max);
    if (threshold != null) {
      y0 = math.min(y0, threshold!);
      y1 = math.max(y1, threshold!);
    }
    if (y1 - y0 < 1e-9) {
      y1 += 1;
      y0 -= 1;
    }
    Offset at((double, double) p) => Offset(
        x1 == x0 ? size.width : (p.$1 - x0) / (x1 - x0) * size.width, size.height - (p.$2 - y0) / (y1 - y0) * (size.height - 8) - 4);
    if (threshold != null) {
      final y = at((x0, threshold!)).dy;
      final p = Paint()
        ..color = thresholdColor
        ..strokeWidth = 1.5;
      for (var x = 0.0; x < size.width; x += 10) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 6, size.width), y), p);
      }
    }
    final path = Path()..moveTo(at(points.first).dx, at(points.first).dy);
    for (final p in points.skip(1)) {
      path.lineTo(at(p).dx, at(p).dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round);
    final m = Paint()..color = markColor;
    for (final p in marks) {
      canvas.drawCircle(at(p), 4, m);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.points != points || old.threshold != threshold || old.color != color || old.marks != marks;
}

/// A horizontal bar showing a share (`.bar`), with a label and a value.
class EscaMeter extends StatelessWidget {
  const EscaMeter({super.key, required this.label, required this.value, required this.fraction, this.tone});

  final String label;
  final String value;
  final double fraction;
  final PillTone? tone;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    final c = switch (tone) { PillTone.warn => t.indicatorWarn, PillTone.critical => t.indicatorCritical, _ => t.primary };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
          Text(value, style: TextStyle(fontSize: 14, color: t.text2, fontFeatures: const [FontFeature.tabularFigures()])),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(value: fraction.clamp(0.0, 1.0), minHeight: 8, backgroundColor: t.chip, color: c),
        ),
      ]),
    );
  }
}

// --- the camera area ---------------------------------------------------------

/// A box drawn over the picture, in frame coordinates (0..1).
@immutable
class EscaBox {
  const EscaBox(this.rect, this.label, {this.warn = false});

  final Rect rect;
  final String label;
  final bool warn;
}

/// `.cam`: the dark camera area with its grid, the picture (when there is
/// one), the boxes, lines and anything placed on top.
class EscaCamView extends StatelessWidget {
  const EscaCamView({
    super.key,
    this.picture,
    this.boxes = const [],
    this.polylines = const [],
    this.zones = const [],
    this.overlay = const [],
    this.dimmed = false,
    this.radius = 10,
  });

  /// The frame, scaled to cover the area.
  final Widget? picture;
  final List<EscaBox> boxes;

  /// Lane lines and counting lines, in frame coordinates.
  final List<List<Offset>> polylines;

  /// Zones (closed polygons) with their names.
  final List<(String, List<Offset>)> zones;
  final List<Widget> overlay;

  /// The last frame kept dim while a new source starts (T5).
  final bool dimmed;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(fit: StackFit.expand, children: [
        CustomPaint(painter: _GridPainter(t.camGround, t.camGrid)),
        if (picture != null) Opacity(opacity: dimmed ? 0.35 : 1, child: picture!),
        CustomPaint(painter: _ShapesPainter(polylines, zones, t.boxObject, t.blue2)),
        LayoutBuilder(builder: (context, c) {
          return Stack(children: [
            for (final b in boxes)
              Positioned(
                left: b.rect.left * c.maxWidth,
                top: b.rect.top * c.maxHeight,
                width: b.rect.width * c.maxWidth,
                height: b.rect.height * c.maxHeight,
                child: _Box(box: b),
              ),
          ]);
        }),
        ...overlay,
      ]),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.box});

  final EscaBox box;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    final c = box.warn ? t.boxWarn : t.boxObject;
    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(
          child: DecoratedBox(
              decoration: BoxDecoration(border: Border.all(color: c, width: 2), borderRadius: BorderRadius.circular(3)))),
      Positioned(
        left: -2,
        top: -21,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
          child: Text(box.label,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w600, color: box.warn ? const Color(0xFF1D1405) : const Color(0xFF06201D))),
        ),
      ),
    ]);
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.ground, this.grid);

  final Color ground, grid;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = ground);
    final p = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 60) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (var y = 0.0; y < size.height; y += 60) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => old.ground != ground || old.grid != grid;
}

class _ShapesPainter extends CustomPainter {
  _ShapesPainter(this.lines, this.zones, this.lineColor, this.zoneColor);

  final List<List<Offset>> lines;
  final List<(String, List<Offset>)> zones;
  final Color lineColor, zoneColor;

  @override
  void paint(Canvas canvas, Size size) {
    Offset at(Offset o) => Offset(o.dx * size.width, o.dy * size.height);
    final lp = Paint()
      ..color = lineColor.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    for (final l in lines) {
      if (l.length < 2) continue;
      final path = Path()..moveTo(at(l.first).dx, at(l.first).dy);
      for (final o in l.skip(1)) {
        path.lineTo(at(o).dx, at(o).dy);
      }
      canvas.drawPath(path, lp);
    }
    for (final (name, pts) in zones) {
      if (pts.length < 3) continue;
      final path = Path()..addPolygon(pts.map(at).toList(), true);
      canvas.drawPath(path, Paint()..color = zoneColor.withValues(alpha: 0.14));
      canvas.drawPath(
          path,
          Paint()
            ..color = zoneColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
      final tp = TextPainter(
          text: TextSpan(text: name, style: TextStyle(fontFamily: kEscaFontFamily, color: zoneColor, fontSize: 13, fontWeight: FontWeight.w600)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, at(pts.first) + const Offset(6, 4));
    }
  }

  @override
  bool shouldRepaint(_ShapesPainter old) => old.lines != lines || old.zones != zones;
}

/// A pill placed over the camera picture (".pill.mu" on .cam).
class EscaCamPill extends StatelessWidget {
  const EscaCamPill(this.text, {super.key, this.tone});

  final String text;
  final PillTone? tone;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    final (bg, fg) = switch (tone) {
      PillTone.warn => (t.wabg, t.wat),
      PillTone.critical => (t.crbg, t.crt),
      PillTone.ok => (t.okbg, t.okt),
      _ => (const Color(0xFF22303B), const Color(0xFFA9B6C1)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
    );
  }
}

/// A muted pill (".pill.mu"), as used for sizes and tags.
class EscaTag extends StatelessWidget {
  const EscaTag(this.text, {super.key, this.on = false, this.onTap});

  final String text;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: on ? t.blbg : t.chip, borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: on ? t.blt : t.text3)),
      ),
    );
  }
}
