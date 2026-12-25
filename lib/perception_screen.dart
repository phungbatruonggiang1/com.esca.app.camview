// AI Perception (design board 4): Live (P1), Cameras (P7), Tasks (P2),
// Zones (P3), Events (P5), Statistics (P4) and Text (P6).

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'backend.dart';
import 'controller.dart';
import 'kit/kit.dart';

enum PTab { live, cameras, tasks, zones, events, statistics, text }

const ptabTitles = ['Live', 'Cameras', 'Tasks', 'Zones', 'Events', 'Statistics', 'Text'];

String hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String hhmmss(DateTime d) => '${hhmm(d)}:${d.second.toString().padLeft(2, '0')}';

class PerceptionScreen extends StatefulWidget {
  const PerceptionScreen({super.key, required this.c, required this.status, this.initial = PTab.live, this.now});

  final PerceptionController c;
  final StatusSource status;
  final PTab initial;
  final DateTime? now;

  @override
  State<PerceptionScreen> createState() => _PerceptionScreenState();
}

class _PerceptionScreenState extends State<PerceptionScreen> {
  late PTab _tab = widget.initial;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final now = widget.now ?? DateTime.now();
    return Scaffold(
      body: EscaAppFrame(
        app: 'AI Perception',
        status: widget.status,
        now: widget.now,
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            EscaTabBar(title: 'AI Perception', tabs: ptabTitles, selected: _tab.index, onSelect: (i) => setState(() => _tab = PTab.values[i])),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: switch (_tab) {
                  PTab.live => LiveTab(c: c, now: now),
                  PTab.cameras => CamerasTab(c: c, onOpen: (id) {
                      unawaited(c.select(id));
                      setState(() => _tab = PTab.live);
                    }),
                  PTab.tasks => TasksTab(c: c, status: widget.status),
                  PTab.zones => ZonesTab(c: c),
                  PTab.events => EventsTab(c: c),
                  PTab.statistics => StatisticsTab(c: c, now: now),
                  PTab.text => TextTab(c: c),
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The picture of the selected source with its detections and shapes.
class PerceptionView extends StatelessWidget {
  const PerceptionView({super.key, required this.c, this.source, this.overlay = const [], this.showResults = true, this.onTap});

  final PerceptionController c;
  final String? source;
  final List<Widget> overlay;
  final bool showResults;
  final void Function(double x, double y)? onTap;

  @override
  Widget build(BuildContext context) {
    final id = source ?? c.source;
    final mine = id == c.source;
    final img = id == null ? null : c.frames[id];
    final shapes = mine ? c.currentShapes : const <Shape>[];
    final insideTracks = <int>{};
    for (final s in shapes.where((s) => !s.line)) {
      for (final o in c.objects) {
        if (c.insideOf(s.name) > 0 && _inPoly(s.points, o.x + o.w / 2, o.y + o.h)) insideTracks.add(o.track);
      }
    }
    final view = EscaCamView(
      picture: img == null ? null : RawImage(image: img, fit: BoxFit.fill),
      boxes: [
        if (mine && showResults)
          for (final o in c.objects)
            EscaBox(Rect.fromLTWH(o.x, o.y, o.w, o.h),
                insideTracks.contains(o.track) ? '${className(o.cls)} #${o.track} · in zone' : '${className(o.cls)} #${o.track} · ${o.score.toStringAsFixed(2)}',
                warn: insideTracks.contains(o.track)),
      ],
      zones: [for (final s in shapes.where((s) => !s.line)) (s.name, [for (final p in s.points) Offset(p.$1, p.$2)])],
      polylines: [
        for (final s in shapes.where((s) => s.line)) [for (final p in s.points) Offset(p.$1, p.$2)],
        if (mine && c.drawing && c.draft.isNotEmpty) [for (final p in c.draft) Offset(p.$1, p.$2)],
      ],
      overlay: [
        if (img == null)
          Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const EscaSpinner(size: 28),
              const SizedBox(height: 10),
              Text(id == null ? 'No camera source' : 'Waiting for the stream · ${c.sources.where((s) => s.id == id).firstOrNull?.uri ?? id}',
                  style: const TextStyle(color: Color(0xFFC9D3DB), fontSize: 14)),
            ]),
          ),
        ...overlay,
      ],
    );
    if (onTap == null) return view;
    return LayoutBuilder(
      builder: (context, box) => GestureDetector(
        onTapUp: (d) => onTap!(d.localPosition.dx / box.maxWidth, d.localPosition.dy / box.maxHeight),
        child: view,
      ),
    );
  }
}

bool _inPoly(List<(double, double)> poly, double x, double y) {
  var inside = false;
  for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    final (xi, yi) = poly[i];
    final (xj, yj) = poly[j];
    if ((yi > y) != (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) inside = !inside;
  }
  return inside;
}

// --- P1 · Live ------------------------------------------------------------------------

class LiveTab extends StatelessWidget {
  const LiveTab({super.key, required this.c, required this.now});

  final PerceptionController c;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final line = c.currentShapes.where((s) => s.line).firstOrNull;
    final today = DateTime(now.year, now.month, now.day);
    final (ins, outs) = line == null ? (0, 0) : c.crossings(line.name, today);
    final last = c.events.where((e) => e.kind == 'zone').firstOrNull;
    final s = c.stats;
    final det = c.pluginFor(Task.detect);
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: PerceptionView(c: c, overlay: [
          Positioned(
            left: 14,
            bottom: 14,
            child: Row(children: [
              if (c.current != null) EscaCamPill(c.current!.title),
              const SizedBox(width: 8),
              if (det != null) EscaCamPill(det.name),
            ]),
          ),
          Positioned(
            left: 14,
            top: 14,
            child: Wrap(spacing: 8, children: [
              for (final sh in c.currentShapes)
                EscaCamPill(sh.line ? '${sh.name} · count line' : '${sh.name} · ${sh.rule.cls} ≥ ${sh.rule.dwellS} s',
                    tone: sh.line ? PillTone.ok : PillTone.warn),
            ]),
          ),
          if (c.error != null && c.pipeline == null)
            Positioned(right: 14, top: 14, child: EscaCamPill(c.error!, tone: PillTone.critical)),
        ]),
      ),
      const SizedBox(width: 16),
      SizedBox(
        width: 270,
        child: ListView(padding: EdgeInsets.zero, children: [
          EscaStat(
              label: line == null ? 'No count line' : '${line.name} today',
              value: line == null ? '—' : '$ins in · $outs out',
              size: 22,
              caption: line == null ? 'draw one in Zones' : 'since midnight'),
          const SizedBox(height: 14),
          EscaCard(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const EscaLabel('In frame now'),
              const SizedBox(height: 4),
              if (c.inFrame.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: EscaNote('Nothing detected')),
              for (final (i, e) in c.inFrame.entries.indexed)
                EscaRow(label: className(e.key), value: '${e.value}', dense: true, last: i == c.inFrame.length - 1),
            ]),
          ),
          const SizedBox(height: 14),
          EscaCard(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const EscaLabel('Event'),
              const SizedBox(height: 6),
              Text(last?.text ?? 'None yet', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              EscaNote(last == null ? 'zone rules run while this app is open' : '${hhmm(last.time)} · ${last.sent ? 'sent to Home and cloud' : 'kept on the board'}'),
            ]),
          ),
          const SizedBox(height: 14),
          EscaStat(label: 'Pipeline', value: s == null ? '—' : '${s.fps.round()} fps · ${s.p50.round()} ms', size: 20, caption: 'capture to result'),
        ]),
      ),
    ]);
  }
}

// --- P7 · Cameras ---------------------------------------------------------------------

class CamerasTab extends StatelessWidget {
  const CamerasTab({super.key, required this.c, required this.onOpen});

  final PerceptionController c;
  final ValueChanged<String> onOpen;

  Future<void> _add(BuildContext context) async {
    final uri = TextEditingController(text: 'rtsp://');
    final role = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add camera'),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            EscaField(label: 'Address (rtsp://, v4l2:///dev/video0)', controller: uri),
            const SizedBox(height: 12),
            EscaField(label: 'Name, such as Gate', controller: role),
          ]),
        ),
        actions: [
          EscaButton('Cancel', ghost: true, onPressed: () => Navigator.pop(context, false)),
          EscaButton('Add', onPressed: () => Navigator.pop(context, true)),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await escaAct(context, () => c.addCamera(uri.text.trim(), role.text.trim().toLowerCase()), done: 'Camera added');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: 16 / 9,
          children: [
            for (final s in c.sources)
              GestureDetector(
                onTap: () => onOpen(s.id),
                child: PerceptionView(c: c, source: s.id, overlay: [
                  Positioned(left: 12, bottom: 12, child: EscaCamPill('${s.title} · ${s.state}', tone: s.state == 'live' ? null : PillTone.warn)),
                ]),
              ),
            EscaCamView(overlay: [Center(child: EscaButton('+ Add camera', ghost: true, onPressed: () => unawaited(_add(context))))]),
          ],
        ),
      ),
      const SizedBox(height: 10),
      const EscaNote('A tap opens a camera on Live. Each camera runs its own pipeline while it is shown.'),
    ]);
  }
}

// --- P2 · Tasks & models ----------------------------------------------------------------

class TasksTab extends StatefulWidget {
  const TasksTab({super.key, required this.c, required this.status});

  final PerceptionController c;
  final StatusSource status;

  @override
  State<TasksTab> createState() => _TasksTabState();
}

class _TasksTabState extends State<TasksTab> {
  late Set<Task> _on = {...widget.c.tasks};
  late final Map<Task, String> _models = {...widget.c.chosen};
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    String? model(Task t) => t == Task.count || t == Task.track ? null : (c.pluginFor(t) == null ? null : '${c.pluginFor(t)!.name} ${c.pluginFor(t)!.version}');
    return ListView(padding: EdgeInsets.zero, children: [
      EscaNote('Choose what ${c.current?.title ?? 'the camera'} should do. Each task runs its own model in the general vision pipeline.', size: 14),
      const SizedBox(height: 14),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 1.75,
        children: [
          for (final t in Task.values)
            _TaskCard(
              title: taskTitles[t]!,
              summary: taskSummaries[t]!,
              on: _on.contains(t),
              rows: switch (t) {
                Task.count => [('Uses', 'detections + tracker'), ('Lines', '${c.currentShapes.where((s) => s.line).length}')],
                Task.track => [('Tracker', 'esca-visiond, on CPU')],
                Task.gear => [('Needs', 'Detect objects'), ('Model', model(t) ?? 'none installed')],
                _ => [('Model', model(t) ?? 'none installed'), ('Runs on', 'GPU · TensorRT')],
              },
              available: t == Task.count || t == Task.track || model(t) != null,
              onTap: () => setState(() => _on.contains(t) ? _on.remove(t) : _on.add(t)),
              models: [for (final p in c.plugins.where((p) => p.task == t.name)) p.name],
              chosen: _models[t],
              onModel: (m) => setState(() => _models[t] = m),
            ),
        ],
      ),
      const SizedBox(height: 16),
      Row(children: [
        StreamBuilder<EscaStatus>(
          stream: widget.status.updates,
          initialData: widget.status.current,
          builder: (context, snap) =>
              EscaNote('GPU budget granted: ${c.gpuPct == null ? '—' : '${c.gpuPct} %'} · board at L${snap.data?.level.level ?? 0}', size: 14),
        ),
        const Spacer(),
        EscaBusyButton(
          label: 'Apply',
          busyLabel: 'Applying…',
          busy: _busy,
          onPressed: () async {
            setState(() => _busy = true);
            await escaAct(context, () => c.applyTasks(_on, _models), done: 'Tasks applied');
            if (mounted) setState(() => _busy = false);
          },
        ),
      ]),
    ]);
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.title,
    required this.summary,
    required this.on,
    required this.rows,
    required this.available,
    required this.onTap,
    required this.models,
    required this.chosen,
    required this.onModel,
  });

  final String title, summary;
  final bool on, available;
  final List<(String, String)> rows;
  final VoidCallback onTap;
  final List<String> models;
  final String? chosen;
  final ValueChanged<String> onModel;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    return Material(
      color: on ? t.selteal : t.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: on ? t.boxObject : t.line, width: on ? 2 : 1)),
      child: InkWell(
        onTap: available ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
              EscaPill(on ? 'On' : (available ? 'Off' : 'No model'), tone: on ? PillTone.ok : PillTone.info),
            ]),
            const SizedBox(height: 4),
            EscaNote(summary),
            const Spacer(),
            for (final (i, r) in rows.indexed)
              if (r.$1 == 'Model' && models.length > 1)
                Row(children: [
                  Text('Model', style: TextStyle(fontSize: 13, color: t.muted)),
                  const Spacer(),
                  DropdownButton<String>(
                    value: models.contains(chosen) ? chosen : models.first,
                    isDense: true,
                    underline: const SizedBox(),
                    items: [for (final m in models) DropdownMenuItem(value: m, child: Text(m, style: const TextStyle(fontSize: 13)))],
                    onChanged: (v) => v == null ? null : onModel(v),
                  ),
                ])
              else
                EscaRow(label: r.$1, value: r.$2, dense: true, last: i == rows.length - 1),
          ]),
        ),
      ),
    );
  }
}

// --- P3 · Zones & rules ------------------------------------------------------------------

class ZonesTab extends StatelessWidget {
  const ZonesTab({super.key, required this.c});

  final PerceptionController c;

  @override
  Widget build(BuildContext context) {
    final shapes = c.currentShapes;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: PerceptionView(c: c, showResults: false, onTap: c.drawing ? c.addPoint : null, overlay: [
          Positioned(
            left: 14,
            top: 14,
            right: 14,
            child: Wrap(spacing: 0, runSpacing: 8, children: [
              EscaButton('Draw zone', ghost: true, compact: true, onPressed: () => c.beginDraw(line: false)),
              const SizedBox(width: 8),
              EscaButton('Draw line', ghost: true, compact: true, onPressed: () => c.beginDraw(line: true)),
              const SizedBox(width: 8),
              EscaButton('Undo', ghost: true, compact: true, onPressed: c.undo),
              if (c.drawing && !c.drawingLine) ...[
                const SizedBox(width: 8),
                EscaButton('Finish zone', compact: true, onPressed: c.draft.length >= 3 ? c.finishDraw : null),
              ],
            ]),
          ),
          if (c.drawing)
            Positioned(
              left: 14,
              bottom: 14,
              child: EscaCamPill(c.drawingLine ? 'Tap the two ends of the line' : 'Tap the corners of the zone, then Finish zone', tone: PillTone.warn),
            ),
        ]),
      ),
      const SizedBox(width: 16),
      SizedBox(
        width: 330,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: shapes.isEmpty
                ? const Center(child: EscaNote('No zone or line yet: draw one on the picture', size: 14))
                : ListView(padding: EdgeInsets.zero, children: [
                    for (final (i, s) in shapes.indexed) ...[
                      _ShapeCard(c: c, index: i, shape: s),
                      const SizedBox(height: 12),
                    ],
                  ]),
          ),
          const SizedBox(height: 10),
          EscaButton('Save zones', onPressed: () => unawaited(escaAct(context, c.saveShapes, done: 'Zones saved'))),
        ]),
      ),
    ]);
  }
}

class _ShapeCard extends StatelessWidget {
  const _ShapeCard({required this.c, required this.index, required this.shape});

  final PerceptionController c;
  final int index;
  final Shape shape;

  @override
  Widget build(BuildContext context) {
    final r = shape.rule;
    void set(ZoneRule nr) => c.updateShape(index, shape.copyWith(rule: nr));
    return EscaCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(shape.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
          EscaPill(shape.line ? 'Line' : 'Zone', tone: shape.line ? PillTone.ok : PillTone.warn),
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.close, size: 18), onPressed: () => c.removeShape(index)),
        ]),
        if (shape.line)
          const EscaNote('Counts crossings; left to right of its direction is "in"')
        else ...[
          Row(children: [
            const Flexible(child: EscaNote('When a')),
            const SizedBox(width: 6),
            DropdownButton<String>(
              value: const ['person', 'car', 'truck', 'forklift', '*'].contains(r.cls) ? r.cls : 'person',
              isDense: true,
              underline: const SizedBox(),
              items: const [
                DropdownMenuItem(value: 'person', child: Text('person')),
                DropdownMenuItem(value: 'car', child: Text('car')),
                DropdownMenuItem(value: 'truck', child: Text('truck')),
                DropdownMenuItem(value: 'forklift', child: Text('forklift')),
                DropdownMenuItem(value: '*', child: Text('anything')),
              ],
              onChanged: (v) => set(r.copyWith(cls: v)),
            ),
          ]),
          Row(children: [
            const Flexible(child: EscaNote('stays inside for more than')),
            const SizedBox(width: 6),
            DropdownButton<int>(
              value: const [0, 5, 10, 30, 60].contains(r.dwellS) ? r.dwellS : 10,
              isDense: true,
              underline: const SizedBox(),
              items: [for (final s in const [0, 5, 10, 30, 60]) DropdownMenuItem(value: s, child: Text('$s s'))],
              onChanged: (v) => set(r.copyWith(dwellS: v)),
            ),
          ]),
          EscaRow(label: 'Notify Home', dense: true, trailing: EscaSwitch(value: r.notifyHome, onChanged: (v) => set(r.copyWith(notifyHome: v)))),
          EscaRow(label: 'Send to cloud', dense: true, trailing: EscaSwitch(value: r.cloud, onChanged: (v) => set(r.copyWith(cloud: v)))),
          EscaRow(
            label: 'Trigger device',
            dense: true,
            last: true,
            trailing: FutureBuilder<List<(String, String)>>(
              future: c.backend.devices(),
              builder: (context, snap) {
                final devs = snap.data ?? const [];
                return DropdownButton<String?>(
                  value: devs.any((d) => d.$1 == r.device) ? r.device : null,
                  isDense: true,
                  underline: const SizedBox(),
                  hint: const Text('None'),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('None')),
                    for (final d in devs) DropdownMenuItem<String?>(value: d.$1, child: Text(d.$2.isEmpty ? d.$1 : d.$2)),
                  ],
                  onChanged: (v) => set(v == null ? r.copyWith(clearDevice: true) : r.copyWith(device: v)),
                );
              },
            ),
          ),
        ],
      ]),
    );
  }
}

// --- P5 · Events ---------------------------------------------------------------------------

class EventsTab extends StatefulWidget {
  const EventsTab({super.key, required this.c});

  final PerceptionController c;

  @override
  State<EventsTab> createState() => _EventsTabState();
}

(String, PillTone) eventPill(PerceptionEvent e) => switch (e.kind) {
      'zone' => ('Zone', PillTone.warn),
      'gear' => ('Gear', PillTone.warn),
      'count' => ('Count', PillTone.ok),
      'text' => ('Text', PillTone.info),
      _ => (e.kind, PillTone.info),
    };

class _EventsTabState extends State<EventsTab> {
  PerceptionEvent? _sel;

  @override
  Widget build(BuildContext context) {
    final t = EscaTokens.of(context);
    // Crossings are counted in Statistics; here the events worth a look.
    final list = widget.c.events.where((e) => e.kind != 'count').toList();
    final sel = _sel ?? list.firstOrNull;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: EscaCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: list.isEmpty
              ? const Center(child: EscaNote('No event yet', size: 14))
              : ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final e = list[i];
                    final (label, tone) = eventPill(e);
                    return InkWell(
                      onTap: () => setState(() => _sel = e),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                            color: identical(e, sel) ? t.sel : null,
                            border: i == list.length - 1 ? null : Border(bottom: BorderSide(color: t.line))),
                        child: Row(children: [
                          SizedBox(width: 70, child: Align(alignment: Alignment.centerLeft, child: EscaPill(label, tone: tone))),
                          Expanded(child: Text(e.text, style: TextStyle(fontSize: 14, decoration: e.falseAlarm ? TextDecoration.lineThrough : null))),
                          Text('${e.source} · ${hhmm(e.time)}', style: TextStyle(fontSize: 13, color: t.muted)),
                          const SizedBox(width: 12),
                          EscaPill(e.sent ? 'Sent' : 'Kept', tone: e.sent ? PillTone.ok : PillTone.info),
                        ]),
                      ),
                    );
                  },
                ),
        ),
      ),
      const SizedBox(width: 16),
      SizedBox(
        width: 400,
        child: sel == null
            ? const SizedBox()
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: EscaCamView(boxes: [
                    if (sel.box != null && sel.box!.length == 4)
                      EscaBox(Rect.fromLTWH(sel.box![0], sel.box![1], sel.box![2], sel.box![3]), className(sel.cls ?? ''), warn: true),
                  ]),
                ),
                const SizedBox(height: 14),
                EscaCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(sel.text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    EscaNote(sel.seconds == null
                        ? '${hhmmss(sel.time)} · ${sel.source}'
                        : '${hhmmss(sel.time.subtract(Duration(seconds: sel.seconds!)))} – ${hhmmss(sel.time)} · ${sel.source}'),
                    const SizedBox(height: 12),
                    EscaButton(sel.falseAlarm ? 'Marked false alarm' : 'Mark false alarm',
                        ghost: true, onPressed: sel.falseAlarm ? null : () => widget.c.markFalseAlarm(sel)),
                  ]),
                ),
              ]),
      ),
    ]);
  }
}

// --- P4 · Statistics -------------------------------------------------------------------------

class StatisticsTab extends StatefulWidget {
  const StatisticsTab({super.key, required this.c, required this.now});

  final PerceptionController c;
  final DateTime now;

  @override
  State<StatisticsTab> createState() => _StatisticsTabState();
}

class _StatisticsTabState extends State<StatisticsTab> {
  int _days = 1;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final t = EscaTokens.of(context);
    final now = widget.now;
    final from = DateTime(now.year, now.month, now.day).subtract(Duration(days: _days - 1));
    final lines = {for (final s in c.shapes.values.expand((x) => x)) if (s.line) s.name, for (final e in c.events) if (e.line != null) e.line!}.toList();
    final line = lines.firstOrNull;
    final (ins, outs) = line == null ? (0, 0) : c.crossings(line, from);
    final zoneEvents = c.events.where((e) => e.kind == 'zone' && !e.time.isBefore(from) && !e.falseAlarm).length;
    final hours = line == null ? List.filled(24, (0, 0)) : c.perHour(line, from);
    var occ = 0, peak = 0, peakHour = 0;
    for (var h = 0; h < 24; h++) {
      occ += hours[h].$1 - hours[h].$2;
      if (occ > peak) {
        peak = occ;
        peakHour = h;
      }
    }
    return ListView(padding: EdgeInsets.zero, children: [
      Row(children: [
        for (final (label, d) in [('Today', 1), ('7 days', 7), ('30 days', 30)]) ...[
          EscaTag(label, on: _days == d, onTap: () => setState(() => _days = d)),
          const SizedBox(width: 8),
        ],
        const Spacer(),
        EscaButton('Export CSV', ghost: true, onPressed: () => unawaited(escaAct(context, () => _export(c, from)))),
      ]),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: EscaStat(label: line == null ? 'No count line' : 'In · $line', value: '$ins')),
        const SizedBox(width: 14),
        Expanded(child: EscaStat(label: 'Out', value: '$outs')),
        const SizedBox(width: 14),
        Expanded(child: EscaStat(label: 'Peak occupancy', value: '$peak', caption: peak == 0 ? 'from crossings' : 'at ${peakHour.toString().padLeft(2, '0')}:00')),
        const SizedBox(width: 14),
        Expanded(child: EscaStat(label: 'Zone events', value: '$zoneEvents')),
      ]),
      const SizedBox(height: 16),
      EscaCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          EscaCardTitle(line == null ? 'Crossings per hour' : 'Crossings of $line per hour', trailing: const EscaNote('in · out')),
          SizedBox(height: 200, child: CustomPaint(painter: _Bars(hours, t.primary, t.boxObject, t.muted))),
        ]),
      ),
    ]);
  }

  Future<void> _export(PerceptionController c, DateTime from) async {
    final dir = Directory('${Platform.environment['HOME'] ?? '/tmp'}/esca-exports');
    await dir.create(recursive: true);
    final f = File('${dir.path}/perception-${DateTime.now().millisecondsSinceEpoch}.csv');
    final rows = ['time,kind,source,line,direction,class,text'];
    for (final e in c.events.where((e) => !e.time.isBefore(from))) {
      rows.add('${e.time.toIso8601String()},${e.kind},${e.source},${e.line ?? ''},${e.direction},${e.cls ?? ''},"${e.text.replaceAll('"', "'")}"');
    }
    await f.writeAsString(rows.join('\n'));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved ${f.path}')));
  }
}

class _Bars extends CustomPainter {
  _Bars(this.hours, this.inColor, this.outColor, this.label);

  final List<(int, int)> hours;
  final Color inColor, outColor, label;

  @override
  void paint(Canvas canvas, Size size) {
    final first = math.max(0, hours.indexWhere((h) => h.$1 + h.$2 > 0) - 1);
    final shown = hours.sublist(first < 0 ? 6 : math.min(first, 6));
    final start = 24 - shown.length;
    final top = shown.fold<int>(1, (m, h) => math.max(m, math.max(h.$1, h.$2)));
    final w = size.width / shown.length;
    final h = size.height - 20;
    for (var i = 0; i < shown.length; i++) {
      final x = i * w;
      final bi = shown[i].$1 / top * h, bo = shown[i].$2 / top * h;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + w * 0.15, h - bi, w * 0.3, bi), const Radius.circular(3)), Paint()..color = inColor);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + w * 0.5, h - bo, w * 0.3, bo), const Radius.circular(3)), Paint()..color = outColor);
      (TextPainter(
              text: TextSpan(text: (start + i).toString().padLeft(2, '0'), style: TextStyle(fontFamily: kEscaFontFamily, fontSize: 11, color: label)),
              textDirection: TextDirection.ltr)
            ..layout())
          .paint(canvas, Offset(x + w * 0.3, h + 4));
    }
  }

  @override
  bool shouldRepaint(_Bars old) => old.hours != hours;
}

// --- P6 · Text (OCR) -------------------------------------------------------------------------

class TextTab extends StatefulWidget {
  const TextTab({super.key, required this.c});

  final PerceptionController c;

  @override
  State<TextTab> createState() => _TextTabState();
}

class _TextTabState extends State<TextTab> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final reads = c.events.where((e) => e.kind == 'text' && e.text.toLowerCase().contains(_q.toLowerCase())).toList();
    final ocr = c.pluginFor(Task.ocr);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        SizedBox(width: 380, child: EscaField(label: 'Search text read by cameras', onChanged: (v) => setState(() => _q = v))),
      ]),
      const SizedBox(height: 16),
      Expanded(
        child: reads.isEmpty
            ? Center(
                child: EscaNote(
                    ocr == null
                        ? 'No OCR model is installed. Add one to esca-visiond, then turn Read text on in Tasks.'
                        : (c.tasks.contains(Task.ocr) ? 'Nothing read yet' : 'Read text is off; turn it on in Tasks.'),
                    size: 15))
            : GridView.count(
                crossAxisCount: 3,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 1.6,
                children: [
                  for (final e in reads)
                    EscaCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(e.text, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 1)),
                        const Spacer(),
                        EscaNote('${className(e.cls ?? 'text')} · ${e.source} · ${hhmm(e.time)}'),
                      ]),
                    ),
                ],
              ),
      ),
    ]);
  }
}
