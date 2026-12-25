import 'dart:io';

import 'package:esca_camview/backend.dart';
import 'package:esca_camview/controller.dart';
import 'package:esca_camview/kit/kit.dart';
import 'package:esca_camview/main.dart';
import 'package:esca_camview/perception_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_backend.dart';

final now = DateTime.now();

Future<(PerceptionController, FakePerceptionBackend)> openApp(WidgetTester tester, {PTab tab = PTab.live}) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final b = FakePerceptionBackend();
  final c = PerceptionController(b, tickEvery: const Duration(hours: 1), saveEvery: const Duration(hours: 1));
  await tester.runAsync(c.start);
  await tester.pumpWidget(PerceptionApp(controller: c, status: FixedStatusSource(), ready: Future.value(), initial: tab, now: now));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 200));
  addTearDown(c.dispose);
  return (c, b);
}

void main() {
  test('shapes and rules survive a round trip through JSON', () {
    const s = Shape(name: 'Zone B', points: [(0.1, 0.2), (0.3, 0.4), (0.5, 0.6)], rule: ZoneRule(cls: 'person', dwellS: 30, cloud: false, device: 'dio5'));
    final back = Shape.fromJson(s.toJson());
    expect(back.points, s.points);
    expect(back.rule.dwellS, 30);
    expect(back.rule.cloud, isFalse);
    expect(back.rule.device, 'dio5');
    expect(const Plugin('plate-ocr', 'general', '1').task, 'ocr');
  });

  testWidgets('live: the detector runs on the first camera with its zones', (tester) async {
    final (c, b) = await openApp(tester);
    expect(b.calls.take(2), ['start cam1 detector-yolox', 'shapes p1 Zone B,Gate 1']);
    expect(find.text('cam1 · Gate'), findsOneWidget);
    b.results$.add(people);
    await tester.pump();
    expect(find.text('Person #41 · 0.93'), findsOneWidget);
    expect(find.text('Forklift'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('GATE 1 TODAY'), findsOneWidget);
  });

  testWidgets('crossings are counted in and out', (tester) async {
    final (c, b) = await openApp(tester);
    b.events$.add(const VisionEvent('p1', 'cross', 'Gate 1', 41, 'person', 1));
    b.events$.add(const VisionEvent('p1', 'cross', 'Gate 1', 42, 'person', 1));
    b.events$.add(const VisionEvent('p1', 'cross', 'Gate 1', 43, 'person', -1));
    await tester.pump();
    expect(find.text('2 in · 1 out'), findsOneWidget);
    expect(c.crossings('Gate 1', DateTime(2000)), (2, 1));
  });

  testWidgets('a person staying in a zone past its time fires the rule once', (tester) async {
    final (c, b) = await openApp(tester);
    b.results$.add(people);
    b.events$.add(const VisionEvent('p1', 'enter', 'Zone B', 39, 'person', 0));
    await tester.pump();
    final zone = c.currentShapes.first.copyWith(rule: const ZoneRule(dwellS: 10, device: 'dio5'));
    await tester.runAsync(() => c.fire(zone, 39, 'person', 14, people.objects[1]));
    await tester.pump();
    expect(b.calls, contains('notify Person #39 in Zone B · cam1 · Gate · for 14 s'));
    expect(b.calls, contains('cloud zone Zone B'));
    expect(b.calls, contains('device dio5 on'));
    expect(find.text('Person #39 in Zone B for 14 s'), findsOneWidget);
  });

  testWidgets('zones: a line is drawn by two taps and saved', (tester) async {
    final (c, b) = await openApp(tester, tab: PTab.zones);
    await tester.tap(find.text('Draw line'));
    await tester.pump();
    c.addPoint(0.2, 0.5);
    c.addPoint(0.6, 0.5);
    await tester.pump();
    expect(c.currentShapes.last.name, 'Line 2');
    expect(c.currentShapes.last.line, isTrue);
    await tester.tap(find.text('Save zones'));
    await tester.pump();
    await tester.pump();
    expect(b.calls, contains('save shapes'));
    expect(b.calls.last, 'shapes p1 Zone B,Gate 1,Line 2');
    c.undo();
    expect(c.currentShapes.length, 2);
  });

  testWidgets('tasks: applying restarts the pipeline', (tester) async {
    final (c, b) = await openApp(tester, tab: PTab.tasks);
    expect(find.text('Detect objects'), findsWidgets);
    expect(find.text('No model'), findsNWidgets(3));
    expect(find.textContaining('GPU budget granted: 41 %'), findsOneWidget);
    await tester.tap(find.text('Apply'));
    await tester.pump();
    await tester.pump();
    expect(b.calls, contains('stop p1'));
    expect(b.calls.where((x) => x.startsWith('start')).length, 2);
  });

  testWidgets('cameras: every source with its state; a new one is added', (tester) async {
    final (c, b) = await openApp(tester, tab: PTab.cameras);
    expect(find.text('cam1 · Gate · live'), findsOneWidget);
    expect(find.text('cam2 · Press 3 · live'), findsOneWidget);
    await tester.tap(find.text('+ Add camera'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(TextFormField).first, 'rtsp://10.42.0.62/cam3');
    await tester.enterText(find.byType(TextFormField).last, 'Plates');
    await tester.tap(find.text('Add'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 100));
    expect(b.calls, contains('add rtsp://10.42.0.62/cam3 plates'));
  });

  testWidgets('events: a false alarm is marked', (tester) async {
    final (c, b) = await openApp(tester, tab: PTab.events);
    await tester.runAsync(() => c.fire(c.currentShapes.first, 39, 'person', 14, people.objects[1]));
    await tester.pump();
    expect(find.text('Zone'), findsWidgets);
    await tester.tap(find.text('Mark false alarm'));
    await tester.pump();
    expect(c.events.first.falseAlarm, isTrue);
  });

  testWidgets('statistics: crossings per period', (tester) async {
    final (c, b) = await openApp(tester, tab: PTab.statistics);
    b.events$.add(const VisionEvent('p1', 'cross', 'Gate 1', 1, 'person', 1));
    await tester.pump();
    expect(find.text('IN · GATE 1'), findsOneWidget);
    expect(find.text('1'), findsWidgets);
  });

  testWidgets('text: says why nothing is read', (tester) async {
    await openApp(tester, tab: PTab.text);
    expect(find.textContaining('No OCR model is installed'), findsOneWidget);
  });

  test('events are kept and read back', () async {
    final dir = Directory.systemTemp.createTempSync('pe');
    addTearDown(() => dir.deleteSync(recursive: true));
    final b = DBusPerceptionBackend.forFiles(dir.path);
    await b.saveEvents([PerceptionEvent(time: DateTime.now(), kind: 'count', text: 't', source: 'cam1', line: 'Gate 1', direction: 1)]);
    final back = await b.loadEvents();
    expect(back.single.line, 'Gate 1');
    await b.saveShapes({'cam1': [const Shape(name: 'Z', points: [(0, 0), (1, 0), (1, 1)])]});
    expect((await b.loadShapes())['cam1']!.single.name, 'Z');
  });
}
