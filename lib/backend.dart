// What AI Perception reads and asks for, behind an interface so its screens
// can be tested without the bus.
//
//   Camera1        sources (ListSources, AddSource, RemoveSource), frames (ring), clips
//   Vision1        general pipelines (CreatePipeline kind "general"), SetZones,
//                  SetLines, Results, Event, GetStats, ListPlugins
//   Notification1  events shown on Home (Notify)
//   Cloud1         events sent to the cloud (ReportEvent)
//   Iot1           a device a rule switches (Command, checked by esca-guardd)
//   Inference1     the GPU budget granted

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';

import 'camera_feed.dart';
import 'kit/kit.dart';

@immutable
class CamSource {
  const CamSource(this.id, this.uri, this.role, this.state);

  final String id, uri, role, state;

  String get title => role.isEmpty || role == 'external' ? id : '$id · ${role[0].toUpperCase()}${role.substring(1)}';
}

@immutable
class Plugin {
  const Plugin(this.name, this.kind, this.version);

  final String name, kind, version;

  /// What the plugin does, from its name: detect, ocr, classify or gear.
  String get task {
    final n = name.toLowerCase();
    if (n.contains('ocr') || n.contains('text') || n.contains('plate')) return 'ocr';
    if (n.contains('class')) return 'classify';
    if (n.contains('helmet') || n.contains('gear') || n.contains('ppe')) return 'gear';
    return 'detect';
  }
}

@immutable
class Detection {
  const Detection(this.track, this.cls, this.score, this.x, this.y, this.w, this.h);

  final int track;
  final String cls;
  final double score;
  final double x, y, w, h;
}

@immutable
class VisionResults {
  const VisionResults(this.pipeline, this.seq, this.objects);

  final String pipeline;
  final int seq;
  final List<Detection> objects;
}

/// Vision1.Event: enter, leave or cross of a zone or line, or a restart.
@immutable
class VisionEvent {
  const VisionEvent(this.pipeline, this.type, this.name, this.track, this.cls, this.direction);

  final String pipeline, type, name;
  final int track;
  final String cls;
  final int direction;
}

@immutable
class PipelineStats {
  const PipelineStats({this.fps = 0, this.p50 = 0, this.counts = const {}, this.plugin = '', this.allowedFps = 0});

  final double fps, p50, allowedFps;

  /// Crossings per line per class since the pipeline started.
  final Map<String, Map<String, int>> counts;
  final String plugin;
}

/// A shape on the picture: a zone (polygon) or a counting line.
@immutable
class Shape {
  const Shape({required this.name, required this.points, this.line = false, this.rule = const ZoneRule()});

  factory Shape.fromJson(Map<String, Object?> j) => Shape(
        name: j['name'] as String? ?? '',
        line: j['line'] == true,
        points: [
          for (final p in (j['points'] as List? ?? const []))
            (((p as List)[0] as num).toDouble(), (p[1] as num).toDouble()),
        ],
        rule: j['rule'] is Map ? ZoneRule.fromJson((j['rule'] as Map).cast<String, Object?>()) : const ZoneRule(),
      );

  final String name;
  final List<(double, double)> points;
  final bool line;
  final ZoneRule rule;

  Shape copyWith({String? name, List<(double, double)>? points, ZoneRule? rule}) =>
      Shape(name: name ?? this.name, points: points ?? this.points, line: line, rule: rule ?? this.rule);

  Map<String, Object?> toJson() => {
        'name': name,
        'line': line,
        'points': [for (final p in points) [p.$1, p.$2]],
        'rule': rule.toJson(),
      };
}

/// What happens when something stays in a zone (P3).
@immutable
class ZoneRule {
  const ZoneRule({this.cls = 'person', this.dwellS = 10, this.notifyHome = true, this.cloud = true, this.device, this.deviceCommand = 'on'});

  factory ZoneRule.fromJson(Map<String, Object?> j) => ZoneRule(
        cls: j['class'] as String? ?? 'person',
        dwellS: (j['dwell_s'] as num?)?.toInt() ?? 10,
        notifyHome: j['notify'] != false,
        cloud: j['cloud'] != false,
        device: j['device'] as String?,
        deviceCommand: j['command'] as String? ?? 'on',
      );

  final String cls;
  final int dwellS;
  final bool notifyHome, cloud;

  /// An Iot1 device id to switch, and the command.
  final String? device;
  final String deviceCommand;

  ZoneRule copyWith({String? cls, int? dwellS, bool? notifyHome, bool? cloud, String? device, bool clearDevice = false}) => ZoneRule(
        cls: cls ?? this.cls,
        dwellS: dwellS ?? this.dwellS,
        notifyHome: notifyHome ?? this.notifyHome,
        cloud: cloud ?? this.cloud,
        device: clearDevice ? null : (device ?? this.device),
        deviceCommand: deviceCommand,
      );

  Map<String, Object?> toJson() => {
        'class': cls,
        'dwell_s': dwellS,
        'notify': notifyHome,
        'cloud': cloud,
        if (device != null) 'device': device,
        'command': deviceCommand,
      };
}

/// An event kept for the history and the statistics (P4, P5).
@immutable
class PerceptionEvent {
  const PerceptionEvent({
    required this.time,
    required this.kind,
    required this.text,
    required this.source,
    this.line,
    this.direction = 0,
    this.cls,
    this.box,
    this.sent = false,
    this.falseAlarm = false,
    this.seconds,
  });

  factory PerceptionEvent.fromJson(Map<String, Object?> j) => PerceptionEvent(
        time: DateTime.fromMillisecondsSinceEpoch((j['time'] as num?)?.toInt() ?? 0),
        kind: j['kind'] as String? ?? '',
        text: j['text'] as String? ?? '',
        source: j['source'] as String? ?? '',
        line: j['line'] as String?,
        direction: (j['direction'] as num?)?.toInt() ?? 0,
        cls: j['class'] as String?,
        box: j['box'] is List ? [for (final v in j['box'] as List) (v as num).toDouble()] : null,
        sent: j['sent'] == true,
        falseAlarm: j['false'] == true,
        seconds: (j['seconds'] as num?)?.toInt(),
      );

  final DateTime time;

  /// zone, count, gear, text
  final String kind;
  final String text, source;
  final String? line;
  final int direction;
  final String? cls;
  final List<double>? box;
  final bool sent, falseAlarm;
  final int? seconds;

  PerceptionEvent copyWith({bool? sent, bool? falseAlarm}) => PerceptionEvent(
      time: time,
      kind: kind,
      text: text,
      source: source,
      line: line,
      direction: direction,
      cls: cls,
      box: box,
      sent: sent ?? this.sent,
      falseAlarm: falseAlarm ?? this.falseAlarm,
      seconds: seconds);

  Map<String, Object?> toJson() => {
        'time': time.millisecondsSinceEpoch,
        'kind': kind,
        'text': text,
        'source': source,
        if (line != null) 'line': line,
        if (direction != 0) 'direction': direction,
        if (cls != null) 'class': cls,
        if (box != null) 'box': box,
        if (sent) 'sent': true,
        if (falseAlarm) 'false': true,
        if (seconds != null) 'seconds': seconds,
      };
}

abstract interface class PerceptionBackend {
  Future<List<CamSource>> sources();
  Future<String> addSource(String uri, String role);
  Future<void> removeSource(String id);

  /// A new reader of a source's frames.
  FrameSource frames();

  Future<List<Plugin>> plugins();
  Future<String> startPipeline(String source, String plugin);
  Future<void> stopPipeline(String id);
  Future<void> setShapes(String pipeline, List<Shape> shapes);
  Stream<VisionResults> get results;
  Stream<VisionEvent> get events;
  Future<PipelineStats?> stats(String id);
  Future<int?> gpuGrantedPct();

  Future<void> notify(String title, String body);
  Future<void> reportCloud(String name, Map<String, Object?> body);
  Future<void> deviceCommand(String device, String command);
  Future<List<(String, String)>> devices();

  Future<Map<String, List<Shape>>> loadShapes();
  Future<void> saveShapes(Map<String, List<Shape>> shapes);
  Future<List<PerceptionEvent>> loadEvents();
  Future<void> saveEvents(List<PerceptionEvent> events);

  Future<void> dispose();
}

class DBusPerceptionBackend implements PerceptionBackend {
  DBusPerceptionBackend(DBusClient c, {String? dataDir})
      : _client = c,
        dataDir = dataDir ?? _dataDefault();

  /// Only the files: shapes and events, for tests.
  DBusPerceptionBackend.forFiles(this.dataDir) : _client = null;

  final DBusClient? _client;
  DBusClient get _c => _client!;
  final String dataDir;
  static const _cam = 'vn.sparc.esca.Camera1';
  static const _vis = 'vn.sparc.esca.Vision1';

  static String _dataDefault() {
    final env = Platform.environment;
    return '${env['XDG_DATA_HOME'] ?? '${env['HOME'] ?? '/tmp'}/.local/share'}/esca/perception';
  }

  @override
  Future<List<CamSource>> sources() async {
    final r = await escaCall(_c, _cam, 'ListSources', const []);
    return [
      for (final s in (r.first as DBusArray).children)
        if (s is DBusStruct) CamSource(s.children[0].asString(), s.children[1].asString(), s.children[2].asString(), s.children[3].asString()),
    ];
  }

  @override
  Future<String> addSource(String uri, String role) async =>
      (await escaCall(_c, _cam, 'AddSource', [escaVariants({'uri': uri, 'role': role})])).first.asString();

  @override
  Future<void> removeSource(String id) async {
    await escaCall(_c, _cam, 'RemoveSource', [DBusString(id)]);
  }

  @override
  FrameSource frames() => CameraRingSource(_c, fps: 8);

  @override
  Future<List<Plugin>> plugins() async {
    final r = await escaCall(_c, _vis, 'ListPlugins', const []);
    return [
      for (final p in (r.first as DBusArray).children)
        if (p is DBusStruct) Plugin(p.children[0].asString(), p.children[1].asString(), p.children[2].asString()),
    ];
  }

  @override
  Future<String> startPipeline(String source, String plugin) async => (await escaCall(
          _c, _vis, 'CreatePipeline', [DBusString(source), const DBusString('general'), DBusString(plugin), escaVariants(const {})],
          timeout: const Duration(seconds: 30)))
      .first
      .asString();

  @override
  Future<void> stopPipeline(String id) async {
    await escaCall(_c, _vis, 'DestroyPipeline', [DBusString(id)]);
  }

  DBusArray _shapes(List<Shape> s) => DBusArray(DBusSignature('(sa(dd))'), [
        for (final x in s)
          DBusStruct([
            DBusString(x.name),
            DBusArray(DBusSignature('(dd)'), [for (final p in x.points) DBusStruct([DBusDouble(p.$1), DBusDouble(p.$2)])]),
          ]),
      ]);

  @override
  Future<void> setShapes(String pipeline, List<Shape> shapes) async {
    await escaCall(_c, _vis, 'SetZones', [DBusString(pipeline), _shapes(shapes.where((s) => !s.line).toList())]);
    await escaCall(_c, _vis, 'SetLines', [DBusString(pipeline), _shapes(shapes.where((s) => s.line).toList())]);
  }

  @override
  Stream<VisionResults> get results => escaSignals(_c, _vis, 'Results').map((s) {
        final v = s.values;
        return VisionResults(v[0].asString(), v[1].asUint64(), [
          for (final o in (v[3] as DBusArray).children)
            if (o is DBusStruct)
              Detection(o.children[0].asUint32(), o.children[1].asString(), o.children[2].asDouble(), o.children[3].asDouble(),
                  o.children[4].asDouble(), o.children[5].asDouble(), o.children[6].asDouble()),
        ]);
      });

  @override
  Stream<VisionEvent> get events => escaSignals(_c, _vis, 'Event').map((s) {
        final m = escaDict(s.values[2]);
        return VisionEvent(s.values[0].asString(), s.values[1].asString(), m['name'] as String? ?? '', asInt(m['track']) ?? 0,
            m['class'] as String? ?? '', asInt(m['direction']) ?? 0);
      });

  @override
  Future<PipelineStats?> stats(String id) async {
    final r = await escaTry(_c, _vis, 'GetStats', [DBusString(id)]);
    if (r == null) return null;
    final m = escaDict(r.first);
    final counts = <String, Map<String, int>>{};
    try {
      final j = jsonDecode(m['counts'] as String? ?? '{}') as Map;
      for (final e in j.entries) {
        counts['${e.key}'] = {for (final c in (e.value as Map).entries) '${c.key}': (c.value as num).toInt()};
      }
    } catch (_) {}
    return PipelineStats(
      fps: asDouble(m['fps']) ?? 0,
      p50: asDouble(m['latency_p50_ms']) ?? 0,
      allowedFps: asDouble(m['allowed_fps']) ?? 0,
      counts: counts,
      plugin: m['plugin'] as String? ?? '',
    );
  }

  @override
  Future<int?> gpuGrantedPct() async {
    final r = await escaTry(_c, 'vn.sparc.esca.Inference1', 'GetBudget');
    return r == null ? null : asInt(escaDict(r.first)['granted_pct']);
  }

  @override
  Future<void> notify(String title, String body) async {
    await escaCall(_c, 'vn.sparc.esca.Notification1', 'Notify', [
      const DBusString('perception'),
      const DBusString('warning'),
      const DBusString('toast'),
      DBusString(title),
      DBusString(body),
      DBusArray.string(const []),
      const DBusUint32(6000),
      escaVariants({'key': title}),
    ]);
  }

  @override
  Future<void> reportCloud(String name, Map<String, Object?> body) async {
    await escaCall(_c, 'vn.sparc.esca.Cloud1', 'ReportEvent', [const DBusString('perception'), DBusString(name), DBusString(jsonEncode(body))]);
  }

  @override
  Future<void> deviceCommand(String device, String command) async {
    await escaCall(_c, 'vn.sparc.esca.Iot1', 'Command', [DBusString(device), DBusString(command), escaVariants(const {})],
        timeout: const Duration(seconds: 20));
  }

  @override
  Future<List<(String, String)>> devices() async {
    final r = await escaTry(_c, 'vn.sparc.esca.Iot1', 'ListDevices');
    if (r == null) return const [];
    return [
      for (final d in (r.first as DBusArray).children)
        if (d is DBusStruct) (d.children[0].asString(), d.children[1].asString()),
    ];
  }

  File get _shapesFile => File('$dataDir/shapes.json');
  File get _eventsFile => File('$dataDir/events.jsonl');

  @override
  Future<Map<String, List<Shape>>> loadShapes() async {
    try {
      final j = jsonDecode(await _shapesFile.readAsString()) as Map;
      return {
        for (final e in j.entries) '${e.key}': [for (final s in e.value as List) Shape.fromJson((s as Map).cast<String, Object?>())],
      };
    } catch (_) {
      return {};
    }
  }

  @override
  Future<void> saveShapes(Map<String, List<Shape>> shapes) async {
    await _shapesFile.parent.create(recursive: true);
    await _shapesFile.writeAsString(jsonEncode({for (final e in shapes.entries) e.key: [for (final s in e.value) s.toJson()]}));
  }

  @override
  Future<List<PerceptionEvent>> loadEvents() async {
    try {
      return [
        for (final l in await _eventsFile.readAsLines())
          if (l.trim().isNotEmpty) PerceptionEvent.fromJson((jsonDecode(l) as Map).cast<String, Object?>()),
      ];
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> saveEvents(List<PerceptionEvent> events) async {
    await _eventsFile.parent.create(recursive: true);
    // The last 30 days are kept.
    final from = DateTime.now().subtract(const Duration(days: 30));
    await _eventsFile.writeAsString(events.where((e) => e.time.isAfter(from)).map((e) => jsonEncode(e.toJson())).join('\n'));
  }

  @override
  Future<void> dispose() async => _client?.close();
}
