# Graph Report - flutter-host  (2026-12-01)

## Corpus Check
- 15 files · ~4,298 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 115 nodes · 111 edges · 13 communities (11 shown, 2 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- host_page.dart
- bridge_log.dart
- RunnerTests.swift
- AppDelegate
- main.dart
- okskoe-flutter-host
- HostPage
- MainActivity.kt
- LaunchImage.imageset/README.md

## God Nodes (most connected - your core abstractions)
1. `okskoe-flutter-host` - 6 edges
2. `AppDelegate` - 5 edges
3. `Flutter` - 3 edges
4. `HostPage` - 3 edges
5. `_HostPageState` - 3 edges
6. `MainActivity` - 2 edges
7. `SceneDelegate` - 2 edges
8. `RunnerTests` - 2 edges
9. `App` - 2 edges
10. `Testing` - 1 edges

## Surprising Connections (you probably didn't know these)
- None detected - all connections are within the same source files.

## Import Cycles
- None detected.

## Communities (13 total, 2 thin omitted)

### Community 0 - "host_page.dart"
Cohesion: 0.05
Nodes (43): bridge_log.dart, dart:async, dart:io, InAppWebViewController?, Key, build, createState, _debugPanel (+35 more)

### Community 1 - "bridge_log.dart"
Cohesion: 0.09
Nodes (21): dart:convert, DateTime, addLog, args, bridgeLog, clearLog, countCall, handler (+13 more)

### Community 2 - "RunnerTests.swift"
Cohesion: 0.24
Nodes (6): Flutter, FlutterSceneDelegate, SceneDelegate, RunnerTests, Testing, UIKit

### Community 3 - "AppDelegate"
Cohesion: 0.22
Nodes (7): Any, Bool, FlutterAppDelegate, FlutterImplicitEngineBridge, FlutterImplicitEngineDelegate, AppDelegate, UIApplication

### Community 4 - "main.dart"
Cohesion: 0.20
Nodes (9): host_page.dart, App, build, main, setEnabledSystemUIMode, setPreferredOrientations, package:flutter/services.dart, package:material_ui/material_ui.dart (+1 more)

### Community 5 - "okskoe-flutter-host"
Cohesion: 0.29
Nodes (6): okskoe-flutter-host, Web Inspector, Адреса, Запуск, Мост, Чек-лист ручной проверки

### Community 6 - "HostPage"
Cohesion: 0.50
Nodes (4): HostPage, _HostPageState, State, StatefulWidget

## Knowledge Gaps
- **58 isolated node(s):** `Testing`, `LogLevel`, `LogEntry`, `time`, `handler` (+53 more)
  These have ≤1 connection - possible missing edges or undocumented components.
- **2 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `AppDelegate` connect `AppDelegate` to `RunnerTests.swift`?**
  _High betweenness centrality (0.016) - this node is a cross-community bridge._
- **Why does `HostPage` connect `HostPage` to `host_page.dart`?**
  _High betweenness centrality (0.012) - this node is a cross-community bridge._
- **Why does `_HostPageState` connect `HostPage` to `host_page.dart`?**
  _High betweenness centrality (0.012) - this node is a cross-community bridge._
- **What connects `Testing`, `LogLevel`, `LogEntry` to the rest of the system?**
  _58 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `host_page.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.045454545454545456 - nodes in this community are weakly interconnected._
- **Should `bridge_log.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.09090909090909091 - nodes in this community are weakly interconnected._