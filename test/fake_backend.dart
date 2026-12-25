import 'dart:async';

import 'package:esca_camview/backend.dart';
import 'package:esca_camview/camera_feed.dart';
import 'dart:ui' as ui;

class NoFrames implements FrameSource {
  @override
  Stream<ui.Image> start(String source) => const Stream.empty();
  @override
  Future<void> stop() async {}
}

class FakePerceptionBackend implements PerceptionBackend {
  final calls = <String>[];
  final results$ = StreamController<VisionResults>.broadcast();
  final events$ = StreamController<VisionEvent>.broadcast();
  List<CamSource> srcs = const [CamSource('cam1', 'rtsp://10.42.0.60/cam1', 'gate', 'live'), CamSource('cam2', 'rtsp://10.42.0.61/cam2', 'press 3', 'live')];
  List<Plugin> plugs = const [Plugin('detector-yolox', 'general', '1.2'), Plugin('abnet', 'adas', '0.3')];
  Map<String, List<Shape>> stored = {
    'cam1': [
      const Shape(name: 'Zone B', points: [(0.55, 0.4), (0.95, 0.4), (0.95, 0.95), (0.55, 0.95)]),
      const Shape(name: 'Gate 1', points: [(0.1, 0.7), (0.5, 0.7)], line: true),
    ],
  };
  List<PerceptionEvent> savedEvents = [];
  int next = 1;

  @override
  Future<List<CamSource>> sources() async => srcs;
  @override
  Future<String> addSource(String uri, String role) async {
    calls.add('add $uri $role');
    srcs = [...srcs, CamSource('cam${srcs.length + 1}', uri, role, 'connecting')];
    return srcs.last.id;
  }

  @override
  Future<void> removeSource(String id) async => calls.add('remove $id');
  @override
  FrameSource frames() => NoFrames();
  @override
  Future<List<Plugin>> plugins() async => plugs;
  @override
  Future<String> startPipeline(String source, String plugin) async {
    calls.add('start $source $plugin');
    return 'p${next++}';
  }

  @override
  Future<void> stopPipeline(String id) async => calls.add('stop $id');
  @override
  Future<void> setShapes(String pipeline, List<Shape> shapes) async => calls.add('shapes $pipeline ${shapes.map((s) => s.name).join(',')}');
  @override
  Stream<VisionResults> get results => results$.stream;
  @override
  Stream<VisionEvent> get events => events$.stream;
  @override
  Future<PipelineStats?> stats(String id) async => const PipelineStats(fps: 24, p50: 36, plugin: 'detector-yolox');
  @override
  Future<int?> gpuGrantedPct() async => 41;
  @override
  Future<void> notify(String title, String body) async => calls.add('notify $title · $body');
  @override
  Future<void> reportCloud(String name, Map<String, Object?> body) async => calls.add('cloud $name ${body['zone']}');
  @override
  Future<void> deviceCommand(String device, String command) async => calls.add('device $device $command');
  @override
  Future<List<(String, String)>> devices() async => const [('dio5', 'Warning light')];
  @override
  Future<Map<String, List<Shape>>> loadShapes() async => stored;
  @override
  Future<void> saveShapes(Map<String, List<Shape>> shapes) async {
    calls.add('save shapes');
    stored = shapes;
  }

  @override
  Future<List<PerceptionEvent>> loadEvents() async => savedEvents;
  @override
  Future<void> saveEvents(List<PerceptionEvent> events) async => savedEvents = events;
  @override
  Future<void> dispose() async {}
}

const people = VisionResults('p1', 1, [
  Detection(41, 'person', 0.93, 0.15, 0.35, 0.06, 0.3),
  Detection(39, 'person', 0.91, 0.7, 0.45, 0.07, 0.3),
  Detection(7, 'forklift', 0.91, 0.32, 0.4, 0.15, 0.25),
]);
