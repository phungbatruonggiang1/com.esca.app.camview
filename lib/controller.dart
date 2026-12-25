// The state of AI Perception: the cameras, the task each runs, its zones
// and lines with their rules, and the events and counts that come of them.
//
// Rules run here while the application is open: something of the rule's
// class staying in a zone longer than its time is an event, shown on Home
// (Notification1), sent to the cloud (Cloud1) and, if the rule names one,
// switches a device (Iot1, through esca-guardd).

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'backend.dart';
import 'camera_feed.dart';

/// Tasks of P2. Detect needs a detector; count and track ride on it.
enum Task { detect, count, track, ocr, classify, gear }

const taskTitles = {
  Task.detect: 'Detect objects',
  Task.count: 'Count',
  Task.track: 'Track',
  Task.ocr: 'Read text (OCR)',
  Task.classify: 'Classify',
  Task.gear: 'Safety gear',
};

const taskSummaries = {
  Task.detect: 'People, vehicles, forklifts, helmets',
  Task.count: 'Crossing lines and zone occupancy',
  Task.track: 'Keeps an ID per object across frames',
  Task.ocr: 'Plates, labels, gauges',
  Task.classify: 'Sort parts or scenes into classes',
  Task.gear: 'Helmet and vest checks',
};

String className(String cls) =>
    cls.isEmpty ? 'Object' : '${cls[0].toUpperCase()}${cls.substring(1).replaceAll('_', ' ')}';

class PerceptionController extends ChangeNotifier {
  PerceptionController(this.backend, {this.tickEvery = const Duration(seconds: 1), this.saveEvery = const Duration(seconds: 10)});

  final PerceptionBackend backend;
  final Duration tickEvery, saveEvery;

  List<CamSource> sources = const [];
  String? source;
  List<Plugin> plugins = const [];
  Set<Task> tasks = {Task.detect, Task.count, Task.track};
  Map<Task, String> chosen = {};
  String? pipeline;
  String? error;
  PipelineStats? stats;
  int? gpuPct;

  /// Frames of every source, for Live and the Cameras grid.
  final Map<String, ui.Image> frames = {};
  final Map<String, FrameSource> _readers = {};
  final Map<String, StreamSubscription<ui.Image>> _frameSubs = {};

  List<Detection> objects = const [];
  Map<String, List<Shape>> shapes = {};
  List<PerceptionEvent> events = [];

  /// Zone editing (P3): what is being drawn.
  List<(double, double)> draft = [];
  bool drawingLine = false;
  bool drawing = false;

  /// (zone, track) → since when it is inside, and whether its rule fired.
  final Map<(String, int), (DateTime, bool)> _inside = {};
  final _subs = <StreamSubscription<Object?>>[];
  Timer? _tick, _save, _poll;
  bool _dirty = false, _disposed = false;

  List<Shape> get currentShapes => shapes[source] ?? const [];
  CamSource? get current => sources.where((s) => s.id == source).firstOrNull;

  Plugin? pluginFor(Task t) {
    final candidates = plugins.where((p) => (p.kind == 'general' || p.kind == 'any') && p.task == t.name).toList();
    return candidates.where((p) => p.name == chosen[t]).firstOrNull ?? candidates.firstOrNull;
  }

  Future<void> start() async {
    shapes = await backend.loadShapes();
    events = (await backend.loadEvents()).toList()..sort((a, b) => b.time.compareTo(a.time));
    _subs.add(backend.results.listen((r) {
      if (r.pipeline != pipeline) return;
      objects = r.objects;
      _changed();
    }, onError: (_) {}));
    _subs.add(backend.events.listen(_onEvent, onError: (_) {}));
    try {
      plugins = await backend.plugins();
    } catch (e) {
      error = 'Vision service: $e';
    }
    try {
      sources = await backend.sources();
    } catch (e) {
      error = 'Camera service: $e';
    }
    for (final s in sources) {
      _watchFrames(s.id);
    }
    if (sources.isNotEmpty) await select(sources.first.id);
    gpuPct = await backend.gpuGrantedPct();
    _tick = Timer.periodic(tickEvery, (_) => _checkRules());
    _save = Timer.periodic(saveEvery, (_) => _persist());
    _poll = Timer.periodic(const Duration(seconds: 2), (_) => _pollStats());
    _changed();
  }

  void _watchFrames(String id) {
    if (_readers.containsKey(id)) return;
    final r = backend.frames();
    _readers[id] = r;
    _frameSubs[id] = r.start(id).listen((img) {
      final old = frames[id];
      frames[id] = img;
      if (old != null && old != img) old.dispose();
      _changed();
    }, onError: (_) {});
  }

  Future<void> _pollStats() async {
    final p = pipeline;
    if (p == null) return;
    stats = await backend.stats(p);
    _changed();
  }

  Future<void> select(String id) async {
    if (pipeline != null) {
      final old = pipeline!;
      pipeline = null;
      unawaited(backend.stopPipeline(old).catchError((_) {}));
    }
    source = id;
    objects = const [];
    _inside.clear();
    _changed();
    await _startPipeline();
  }

  Future<void> _startPipeline() async {
    final s = source;
    if (s == null || !tasks.contains(Task.detect)) return;
    final p = pluginFor(Task.detect);
    if (p == null) {
      error = 'No detection model is installed (esca-visiond lists none)';
      _changed();
      return;
    }
    try {
      pipeline = await backend.startPipeline(s, p.name);
      error = null;
      await backend.setShapes(pipeline!, currentShapes);
    } catch (e) {
      error = '$e';
    }
    _changed();
  }

  /// P2 · Apply.
  Future<void> applyTasks(Set<Task> next, Map<Task, String> models) async {
    tasks = {...next, if (next.contains(Task.count) || next.contains(Task.gear)) Task.detect};
    chosen = models;
    if (pipeline != null) {
      await backend.stopPipeline(pipeline!).catchError((_) {});
      pipeline = null;
    }
    await _startPipeline();
  }

  Future<void> addCamera(String uri, String role) async {
    final id = await backend.addSource(uri, role);
    sources = await backend.sources();
    _watchFrames(id);
    _changed();
  }

  // --- zones and lines ---------------------------------------------------------------

  void beginDraw({required bool line}) {
    drawing = true;
    drawingLine = line;
    draft = [];
    _changed();
  }

  /// A tap on the picture while drawing; a line ends at its second point.
  void addPoint(double x, double y) {
    if (!drawing) return;
    draft = [...draft, (x.clamp(0, 1), y.clamp(0, 1))];
    if (drawingLine && draft.length == 2) finishDraw();
    _changed();
  }

  void finishDraw() {
    final s = source;
    if (s == null) return;
    final need = drawingLine ? 2 : 3;
    if (draft.length >= need) {
      final list = currentShapes;
      final n = list.where((x) => x.line == drawingLine).length + 1;
      final name = drawingLine ? 'Line $n' : 'Zone ${String.fromCharCode(64 + n)}';
      shapes = {...shapes, s: [...list, Shape(name: name, points: draft, line: drawingLine)]};
    }
    draft = [];
    drawing = false;
    _changed();
  }

  void undo() {
    final s = source;
    if (drawing && draft.isNotEmpty) {
      draft = draft.sublist(0, draft.length - 1);
    } else if (s != null && currentShapes.isNotEmpty) {
      shapes = {...shapes, s: currentShapes.sublist(0, currentShapes.length - 1)};
    }
    _changed();
  }

  void updateShape(int index, Shape shape) {
    final s = source;
    if (s == null) return;
    final list = [...currentShapes];
    list[index] = shape;
    shapes = {...shapes, s: list};
    _changed();
  }

  void removeShape(int index) {
    final s = source;
    if (s == null) return;
    shapes = {...shapes, s: [...currentShapes]..removeAt(index)};
    _changed();
  }

  Future<void> saveShapes() async {
    await backend.saveShapes(shapes);
    if (pipeline != null) await backend.setShapes(pipeline!, currentShapes);
  }

  // --- events and rules -------------------------------------------------------------

  void _onEvent(VisionEvent e) {
    if (e.pipeline != pipeline) return;
    final now = DateTime.now();
    switch (e.type) {
      case 'enter':
        _inside[(e.name, e.track)] = (now, false);
      case 'leave':
        _inside.remove((e.name, e.track));
      case 'cross':
        final dir = e.direction > 0 ? 'in' : 'out';
        _record(PerceptionEvent(
          time: now,
          kind: 'count',
          text: '${className(e.cls)} #${e.track} crossed ${e.name} ($dir)',
          source: source ?? '',
          line: e.name,
          direction: e.direction,
          cls: e.cls,
        ));
      case 'text':
        _record(PerceptionEvent(time: now, kind: 'text', text: e.name, source: source ?? '', cls: e.cls));
    }
    _changed();
  }

  Shape? _zone(String name) => currentShapes.where((s) => !s.line && s.name == name).firstOrNull;

  /// Fires the rules whose dwell time has passed (called every second).
  void _checkRules() {
    final now = DateTime.now();
    for (final entry in _inside.entries.toList()) {
      final (zoneName, track) = entry.key;
      final (since, fired) = entry.value;
      if (fired) continue;
      final zone = _zone(zoneName);
      if (zone == null) continue;
      final o = objects.where((d) => d.track == track).firstOrNull;
      final cls = o?.cls ?? '';
      if (zone.rule.cls != '*' && cls.isNotEmpty && cls != zone.rule.cls) continue;
      final secs = now.difference(since).inSeconds;
      if (secs < zone.rule.dwellS) continue;
      _inside[entry.key] = (since, true);
      unawaited(fire(zone, track, cls, secs, o));
    }
  }

  Future<void> fire(Shape zone, int track, String cls, int secs, Detection? o) async {
    final title = '${className(cls)} #$track in ${zone.name}';
    final body = '${current?.title ?? source} · for $secs s';
    var sent = false;
    if (zone.rule.notifyHome) {
      try {
        await backend.notify(title, body);
        sent = true;
      } catch (_) {}
    }
    if (zone.rule.cloud) {
      try {
        await backend.reportCloud('zone', {'zone': zone.name, 'track': track, 'class': cls, 'seconds': secs, 'source': source});
        sent = true;
      } catch (_) {}
    }
    if (zone.rule.device != null) {
      try {
        await backend.deviceCommand(zone.rule.device!, zone.rule.deviceCommand);
      } catch (e) {
        error = 'Rule of ${zone.name}: $e';
      }
    }
    _record(PerceptionEvent(
      time: DateTime.now(),
      kind: 'zone',
      text: '$title for $secs s',
      source: source ?? '',
      cls: cls,
      seconds: secs,
      box: o == null ? null : [o.x, o.y, o.w, o.h],
      sent: sent,
    ));
    _changed();
  }

  void _record(PerceptionEvent e) {
    events = [e, ...events];
    _dirty = true;
  }

  void markFalseAlarm(PerceptionEvent e) {
    events = [for (final x in events) identical(x, e) ? x.copyWith(falseAlarm: true) : x];
    _dirty = true;
    _changed();
  }

  Future<void> _persist() async {
    if (!_dirty) return;
    _dirty = false;
    await backend.saveEvents(events).catchError((_) {});
  }

  // --- what the screens count -----------------------------------------------------

  /// Crossings of [line] in and out since [from].
  (int, int) crossings(String line, DateTime from, {String? cls}) {
    var i = 0, o = 0;
    for (final e in events) {
      if (e.kind != 'count' || e.line != line || e.time.isBefore(from) || e.falseAlarm) continue;
      if (cls != null && e.cls != cls) continue;
      if (e.direction > 0) {
        i++;
      } else {
        o++;
      }
    }
    return (i, o);
  }

  /// In and out per hour of the day for [line] since [from].
  List<(int, int)> perHour(String line, DateTime from) {
    final out = List.generate(24, (_) => (0, 0));
    for (final e in events) {
      if (e.kind != 'count' || e.line != line || e.time.isBefore(from)) continue;
      final h = e.time.hour;
      out[h] = e.direction > 0 ? (out[h].$1 + 1, out[h].$2) : (out[h].$1, out[h].$2 + 1);
    }
    return out;
  }

  Map<String, int> get inFrame {
    final m = <String, int>{};
    for (final o in objects) {
      m[o.cls] = (m[o.cls] ?? 0) + 1;
    }
    return m;
  }

  /// Tracks inside each zone right now.
  int insideOf(String zone) => _inside.keys.where((k) => k.$1 == zone).length;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _tick?.cancel();
    _save?.cancel();
    _poll?.cancel();
    unawaited(_persist());
    for (final s in _subs) {
      s.cancel();
    }
    for (final s in _frameSubs.values) {
      s.cancel();
    }
    for (final r in _readers.values) {
      unawaited(r.stop());
    }
    final p = pipeline;
    if (p != null) unawaited(backend.stopPipeline(p).catchError((_) {}));
    super.dispose();
  }
}
