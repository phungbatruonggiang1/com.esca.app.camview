// The frame of every ESCA application screen: the status bar, the level
// strip while esca-guardd is above L0, then the application's own content.
//
// Tapping the status bar opens the notification centre, which belongs to the
// Notification application (vn.sparc.esca.notification): it is asked over
// its own bus name when it is running, or started by esca-appmanagerd with
// the panel to show.

import 'dart:async';

import 'package:dbus/dbus.dart';
import 'package:flutter/material.dart';

import 'bus.dart';
import 'status.dart';
import 'widgets.dart';

const kNotificationUiName = 'vn.sparc.esca.NotificationUi1';
const kNotificationAppId = 'vn.sparc.esca.notification';

/// Opens a panel of the Notification application: center, quick, power or
/// alert. Best effort; nothing happens when neither is reachable.
Future<void> openSystemPanel(String panel, {DBusClient? client}) async {
  final c = client ?? escaBus();
  try {
    final shown = await escaTry(c, kNotificationUiName, 'Show', [DBusString(panel)]);
    if (shown == null) {
      await escaTry(c, 'vn.sparc.esca.AppManager1', 'Launch', [
        const DBusString(kNotificationAppId),
        DBusDict(DBusSignature('s'), DBusSignature('s'), {const DBusString('panel'): DBusString(panel)}),
      ]);
      // ivi-homescreen hands --panel to the Flutter engine, not to main(), so
      // the panel is asked for again once the application owns its name.
      for (var i = 0; i < 40; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        if (await escaTry(c, kNotificationUiName, 'Show', [DBusString(panel)]) != null) break;
      }
    }
  } finally {
    if (client == null) await c.close();
  }
}

class EscaAppFrame extends StatelessWidget {
  const EscaAppFrame({
    super.key,
    required this.app,
    required this.status,
    required this.child,
    this.now,
    this.onStatusTap,
    this.showLevel = true,
    this.banner,
  });

  /// The application's name as the status bar shows it.
  final String app;
  final StatusSource status;
  final Widget child;
  final DateTime? now;

  /// Defaults to opening the notification centre.
  final VoidCallback? onStatusTap;
  final bool showLevel;

  /// Shown under the level strip, such as a reconnecting banner.
  final Widget? banner;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<EscaStatus>(
      stream: status.updates,
      initialData: status.current,
      builder: (context, snap) {
        final s = snap.data ?? const EscaStatus();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onStatusTap ?? () => unawaited(openSystemPanel('center')),
            child: EscaStatusBar(app: app, data: s.bar, now: now),
          ),
          if (showLevel && s.level.level >= 1 && s.level.level <= 2)
            EscaLevelStrip(level: s.level.level, message: s.level.message, onDetails: () => unawaited(openSystemPanel('alert'))),
          if (banner != null) banner!,
          Expanded(child: child),
        ]);
      },
    );
  }
}

/// A screen body with the design's padding (`.main`).
class EscaMain extends StatelessWidget {
  const EscaMain({super.key, required this.child, this.padding = const EdgeInsets.all(20)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(padding: padding, child: child);
}

/// Runs [action] and shows what went wrong, in the service's words, as a
/// snack bar. Returns whether it succeeded.
Future<bool> escaAct(BuildContext context, Future<void> Function() action, {String? done}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await action();
    if (done != null) messenger?.showSnackBar(SnackBar(content: Text(done), duration: const Duration(seconds: 2)));
    return true;
  } catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text('$e'), duration: const Duration(seconds: 4)));
    return false;
  }
}
