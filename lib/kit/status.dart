// What every ESCA screen shows at its top: the status bar (link, cloud,
// temperature, power mode, notifications) and the protection level strip.
//
// Each value comes from the service that owns it: the uplink from
// Settings1, the cloud from Cloud1, the junction temperature from Health1,
// the power mode from Power1, the level from Guard1 and the open
// notifications from Notification1. A service that is not there leaves its
// value absent; nothing is made up.

import 'dart:async';

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';

import 'bus.dart';
import 'widgets.dart';

/// The protection level of esca-guardd (SDD-72), with what it is doing.
@immutable
class GuardLevel {
  const GuardLevel(this.level, [this.reasons = const []]);

  /// 0 normal, 1 watch, 2 shed load, 3 protect.
  final int level;
  final List<String> reasons;

  static const normal = GuardLevel(0);

  String get name => const ['Normal', 'Watching', 'Reducing load', 'Protecting'][level.clamp(0, 3)];

  /// The strip text, such as "Reducing load · temperature".
  String get message => reasons.isEmpty ? name : '$name · ${reasons.map(reasonText).join(', ')}';

  @override
  bool operator ==(Object other) => other is GuardLevel && other.level == level && listEquals(other.reasons, reasons);

  @override
  int get hashCode => Object.hash(level, Object.hashAll(reasons));
}

/// What a guard rule id means to the user (rules.d of esca-guardd).
String reasonText(String id) => switch (id) {
      'tj-watch' => 'temperature high',
      'tj-rising' => 'temperature rising',
      'tj-shed' => 'temperature',
      'tj-protect' => 'critical temperature',
      'memory-pressure' => 'memory pressure',
      'memory-low' => 'memory low',
      'metrics-stale' => 'no health readings',
      _ => id.replaceAll('-', ' '),
    };

@immutable
class EscaStatus {
  const EscaStatus({this.bar = const StatusBarData(), this.level = GuardLevel.normal});

  final StatusBarData bar;
  final GuardLevel level;
}

abstract interface class StatusSource {
  Stream<EscaStatus> get updates;
  EscaStatus get current;
  Future<void> dispose();
}

/// A fixed status, for tests and screenshots.
class FixedStatusSource implements StatusSource {
  FixedStatusSource([this.current = const EscaStatus()]);

  final _controller = StreamController<EscaStatus>.broadcast();

  @override
  EscaStatus current;

  void set(EscaStatus s) {
    current = s;
    _controller.add(s);
  }

  @override
  Stream<EscaStatus> get updates => _controller.stream;

  @override
  Future<void> dispose() => _controller.close();
}

/// The uplink's kind from its interface name.
String linkLabel(String iface) {
  if (iface.isEmpty) return 'No network';
  if (iface.startsWith('wl')) return 'Wi-Fi';
  if (iface.startsWith('ww') || iface.startsWith('lte') || iface.startsWith('usb')) return 'LTE';
  return 'LAN';
}

class DBusStatusSource implements StatusSource {
  DBusStatusSource({DBusClient? client, this.period = const Duration(seconds: 3)})
      : _client = client ?? escaBus(),
        _owned = client == null {
    _subs.add(escaSignals(_client, 'vn.sparc.esca.Guard1', 'LevelChanged').listen((s) {
      // LevelChanged(u level, u previous, as reasons)
      if (s.values.length < 3) return;
      _level = GuardLevel(s.values[0].asUint32(), s.values[2].asStringArray().toList());
      _emit();
    }, onError: (_) {}));
    _subs.add(escaSignals(_client, 'vn.sparc.esca.Settings1', 'UplinkChanged', iface: 'vn.sparc.esca.Settings1.Ethernet')
        .listen((s) {
      _uplink = s.values.first.asString();
      _emit();
    }, onError: (_) {}));
    _timer = Timer.periodic(period, (_) => _poll());
    _poll();
  }

  final DBusClient _client;
  final bool _owned;
  final Duration period;
  final _controller = StreamController<EscaStatus>.broadcast();
  final _subs = <StreamSubscription<Object?>>[];
  Timer? _timer;

  String? _uplink;
  bool? _cloud;
  double? _tj;
  String? _mode;
  int _open = 0;
  GuardLevel _level = GuardLevel.normal;

  @override
  EscaStatus current = const EscaStatus();

  @override
  Stream<EscaStatus> get updates => _controller.stream;

  void _emit() {
    current = EscaStatus(
      bar: StatusBarData(
        link: _uplink == null ? null : linkLabel(_uplink!),
        linkUp: (_uplink ?? '').isNotEmpty,
        cloudUp: _cloud,
        temperature: _tj == null ? null : '${_tj!.round()} °C',
        temperatureWarn: _level.level >= 1,
        powerMode: _mode,
        notifications: _open,
      ),
      level: _level,
    );
    if (!_controller.isClosed) _controller.add(current);
  }

  Future<void> _poll() async {
    final up = await escaTry(_client, 'vn.sparc.esca.Settings1', 'GetUplink', const [], 'vn.sparc.esca.Settings1.Ethernet');
    _uplink = up?.first.asString();
    final cloud = await escaTry(_client, 'vn.sparc.esca.Cloud1', 'GetStatus');
    _cloud = cloud == null ? null : escaDict(cloud.first)['connected'] == true;
    final health = await escaTry(_client, 'vn.sparc.esca.Health1', 'GetSnapshot');
    if (health != null) {
      final m = escaDict(health.first);
      final tj = m['tj_c'];
      _tj = tj is List && tj.isNotEmpty ? asDouble(tj.first) : asDouble(tj);
    } else {
      _tj = null;
    }
    final mode = await escaTry(_client, 'vn.sparc.esca.Power1', 'GetMode');
    _mode = mode?.first.asString();
    final level = await escaTry(_client, 'vn.sparc.esca.Guard1', 'GetLevel');
    if (level != null && level.length >= 2) {
      _level = GuardLevel(level[0].asUint32(), level[1].asStringArray().toList());
    }
    final open = await escaTry(_client, 'vn.sparc.esca.Notification1', 'List', [
      escaVariants({'open': true, 'limit': 100})
    ]);
    _open = open == null ? 0 : (open.first as DBusArray).children.length;
    _emit();
  }

  @override
  Future<void> dispose() async {
    _timer?.cancel();
    for (final s in _subs) {
      await s.cancel();
    }
    await _controller.close();
    if (_owned) await _client.close();
  }
}
