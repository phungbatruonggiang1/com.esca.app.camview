// ESCA AI Perception (design board 4): detection, counting, tracking and
// zones on the cameras, from the general pipeline of esca-visiond.

import 'dart:io';

import 'package:flutter/material.dart';

import 'backend.dart';
import 'controller.dart';
import 'kit/kit.dart';
import 'perception_screen.dart';

void main() {
  final bus = escaBus();
  final c = PerceptionController(DBusPerceptionBackend(bus));
  runApp(PerceptionApp(controller: c, status: DBusStatusSource(client: bus), ready: c.start(), tokens: tokensFor(Platform.environment['ESCA_THEME']), initial: _tabFrom(Platform.environment['ESCA_TAB'])));
}

class PerceptionApp extends StatelessWidget {
  const PerceptionApp({super.key, required this.controller, required this.status, required this.ready, this.tokens = EscaTokens.dark, this.initial = PTab.live, this.now});

  final PerceptionController controller;
  final StatusSource status;
  final Future<void> ready;
  final EscaTokens tokens;
  final PTab initial;
  final DateTime? now;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'AI Perception',
        debugShowCheckedModeBanner: false,
        theme: escaTheme(tokens),
        home: EscaSplashGate(
          ready: ready,
          splash: const EscaAppSplash(title: 'AI Perception', icon: Icons.center_focus_strong_outlined, waitingFor: 'Connecting to the cameras'),
          child: PerceptionScreen(c: controller, status: status, initial: initial, now: now),
        ),
      );
}

/// The tab to open on, by name (ESCA_TAB=live): for screenshots and for
/// other applications that start this one on a given screen.
PTab _tabFrom(String? name) => PTab.values.where((t) => t.name == name).firstOrNull ?? PTab.values.first;
