import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'bridge_log.dart';

const _prefsUrlKey = 'host_url';

class HostPage extends StatefulWidget {
  const HostPage({super.key});

  @override
  State<HostPage> createState() => _HostPageState();
}

class _HostPageState extends State<HostPage> {
  final _urlCtrl = TextEditingController();
  final _jsCtrl = TextEditingController(text: 'window.__bridgeTransport && window.__bridgeTransport()');

  InAppWebViewController? _web;
  Key _webKey = UniqueKey();
  int _generation = 0; // отбрасывает отложенную регистрацию от старого WebView
  String? _loadedUrl;

  bool _loader = true;
  bool _panelOpen = false;
  Offset _fabPos = const Offset(12, 120); // плавающая кнопка debug, перетаскивается

  // debug-режимы
  int _delaySec = 0;
  bool _safeAreaReject = false;
  bool _safeAreaInvalid = false;
  bool _noHandlers = false;

  String get _defaultUrl => Platform.isAndroid ? 'http://10.0.2.2:5173' : 'http://localhost:5173';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final url = p.getString(_prefsUrlKey) ?? _defaultUrl;
      setState(() {
        _urlCtrl.text = url;
        _loadedUrl = url;
      });
    });
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _jsCtrl.dispose();
    super.dispose();
  }

  // ---------- навигация ----------

  Future<void> _open() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) return;
    FocusScope.of(context).unfocus();
    (await SharedPreferences.getInstance()).setString(_prefsUrlKey, url);
    setState(() {
      _loader = true;
      _loadedUrl = url;
    });
    await _web?.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
  }

  void _reload() {
    setState(() => _loader = true);
    _web?.reload();
  }

  /// Пересоздаёт WebView — хендлеры регистрируются заново с текущими debug-режимами.
  void _recreate() {
    setState(() {
      _web = null;
      _loader = true;
      _webKey = UniqueKey();
    });
  }

  // ---------- хендлеры ----------

  void _onWebViewCreated(InAppWebViewController c) {
    _web = c;
    final gen = ++_generation;
    if (_noHandlers) {
      addLog(LogEntry('handlers NOT registered (debug)', level: LogLevel.warn));
      return;
    }
    if (_delaySec == 0) {
      _registerHandlers(c);
    } else {
      addLog(LogEntry('handlers will be registered in ${_delaySec}s', level: LogLevel.warn));
      Future.delayed(Duration(seconds: _delaySec), () {
        if (gen != _generation || !mounted) return;
        _registerHandlers(c);
        addLog(LogEntry('handlers registered (delayed ${_delaySec}s)'));
      });
    }
  }

  void _registerHandlers(InAppWebViewController c) {
    void reg(String name, FutureOr<Object?> Function(List<dynamic> args) fn) {
      c.addJavaScriptHandler(
        handlerName: name,
        callback: (args) async {
          countCall(name);
          try {
            final r = await fn(args);
            addLog(LogEntry(name, args: args, result: r));
            _snack(
              name == 'openDeeplink' ? 'deeplink: ${args.first}' : '$name ${args.isEmpty ? '' : jsonEncode(args)}',
            );
            return r;
          } on ArgumentError catch (e) {
            addLog(LogEntry(name, args: args, result: 'bad args: ${e.message}', level: LogLevel.error));
            _snack('$name: bad args');
            return null;
          } catch (e) {
            addLog(LogEntry(name, args: args, result: 'throw: $e', level: LogLevel.error));
            _snack('$name: throw');
            rethrow;
          }
        },
      );
    }

    reg('hideLoader', (_) {
      setState(() => _loader = false);
      return null;
    });

    reg('close', (_) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('close'),
          content: const Text('Веб попросил закрыть WebView'),
          actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))],
        ),
      );
      return null;
    });

    reg('openDeeplink', (args) {
      _stringArg(args);
      return null;
    });

    reg('openExternalUrl', (args) async {
      final uri = Uri.tryParse(_stringArg(args));
      if (uri == null || !uri.hasScheme) throw ArgumentError('not a url');
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) addLog(LogEntry('openExternalUrl', result: 'launchUrl returned false', level: LogLevel.warn));
      return null;
    });

    reg('share', (args) async {
      if (args.isEmpty || args.first is! Map) throw ArgumentError('expected [{description, url?, imageUrl?}]');
      final m = args.first as Map;
      final desc = m['description'];
      final url = m['url'];
      if (desc is! String) throw ArgumentError('description must be a String');
      if (url != null && url is! String) throw ArgumentError('url must be a String');
      final text = (url is String && url.isNotEmpty) ? '$desc\n$url' : desc;
      final box = context.findRenderObject() as RenderBox?; // iPad требует origin
      await SharePlus.instance.share(
        ShareParams(text: text, sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size),
      );
      return null;
    });

    reg('vibrate', (args) async {
      final style = _stringArg(args);
      switch (style) {
        case 'light':
          await HapticFeedback.lightImpact();
        case 'medium':
          await HapticFeedback.mediumImpact();
        case 'heavy':
          await HapticFeedback.heavyImpact();
        default:
          addLog(LogEntry('vibrate', args: args, result: 'unknown style "$style"', level: LogLevel.warn));
      }
      return null;
    });

    reg('getSafeAreaInsets', (_) {
      if (_safeAreaReject) throw Exception('getSafeAreaInsets reject (debug)');
      if (_safeAreaInvalid) return 'garbage';
      final p = MediaQuery.viewPaddingOf(context);
      return {'top': p.top, 'right': p.right, 'bottom': p.bottom, 'left': p.left};
    });
  }

  String _stringArg(List<dynamic> args) {
    if (args.isEmpty || args.first is! String) throw ArgumentError('expected [String]');
    return args.first as String;
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text, maxLines: 2), duration: const Duration(milliseconds: 1500)));
  }

  Future<void> _runJs() async {
    final src = _jsCtrl.text;
    try {
      final r = await _web?.evaluateJavascript(source: src);
      addLog(LogEntry('evaluateJavascript', args: src, result: r ?? 'null'));
    } catch (e) {
      addLog(LogEntry('evaluateJavascript', args: src, result: '$e', level: LogLevel.error));
    }
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // WebView на весь экран под прозрачными системными барами: отступы веб берёт из getSafeAreaInsets.
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          if (_loadedUrl != null) Positioned.fill(child: _webView()),
          if (_loader)
            const Positioned.fill(
              child: ColoredBox(
                color: Colors.white,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [CircularProgressIndicator(), SizedBox(height: 16), Text('native preloader')],
                ),
              ),
            ),
          if (_panelOpen)
            Positioned(left: 0, right: 0, bottom: 0, child: _debugPanel())
          else
            Positioned(
              left: _fabPos.dx.clamp(0, size.width - 44),
              top: _fabPos.dy.clamp(0, size.height - 44),
              child: GestureDetector(
                onPanUpdate: (d) => setState(() => _fabPos += d.delta),
                onTap: () => setState(() => _panelOpen = true),
                child: ValueListenableBuilder(
                  valueListenable: bridgeLog,
                  builder: (_, log, _) => Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), shape: BoxShape.circle),
                    child: Text('${log.length}', style: const TextStyle(color: Colors.white, fontSize: 12)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _urlBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _urlCtrl,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
              onSubmitted: (_) => _open(),
            ),
          ),
          const SizedBox(width: 4),
          FilledButton(onPressed: _open, child: const Text('Открыть')),
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh), tooltip: 'Reload'),
        ],
      ),
    );
  }

  Widget _webView() {
    return InAppWebView(
      key: _webKey,
      initialUrlRequest: URLRequest(url: WebUri(_loadedUrl!)),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        isInspectable: true,
        mediaPlaybackRequiresUserGesture: false,
        allowsInlineMediaPlayback: true,
        transparentBackground: false,
        useShouldOverrideUrlLoading: true,
        // iOS: не сдвигать контент под safe area — веб сам решает через getSafeAreaInsets
        contentInsetAdjustmentBehavior: ScrollViewContentInsetAdjustmentBehavior.NEVER,
      ),
      onWebViewCreated: _onWebViewCreated,
      shouldOverrideUrlLoading: (controller, action) async {
        final url = action.request.url;
        if (url != null && url.scheme.startsWith('magnit')) {
          addLog(LogEntry('navigation fallback: $url', level: LogLevel.warn));
          _snack('navigation fallback: $url');
          return NavigationActionPolicy.CANCEL;
        }
        return NavigationActionPolicy.ALLOW;
      },
      onConsoleMessage: (controller, msg) {
        addLog(LogEntry('console.${msg.messageLevel.toString().toLowerCase()}', args: msg.message, prefix: '[web]'));
      },
      onReceivedError: (controller, request, error) {
        if (request.isForMainFrame ?? true) {
          addLog(LogEntry('load error ${request.url}', result: error.description, level: LogLevel.error));
        }
      },
    );
  }

  Widget _debugPanel() {
    final scheme = Theme.of(context).colorScheme;
    final mq = MediaQuery.of(context);
    return Material(
      elevation: 8,
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.96),
      child: Padding(
        // над клавиатурой и home indicator
        padding: EdgeInsets.only(bottom: mq.viewInsets.bottom > 0 ? mq.viewInsets.bottom : mq.viewPadding.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: () => setState(() => _panelOpen = false),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  children: [
                    const Icon(Icons.expand_more),
                    const SizedBox(width: 6),
                    ValueListenableBuilder(
                      valueListenable: bridgeLog,
                      builder: (_, log, _) => Text('debug · ${log.length} записей'),
                    ),
                  ],
                ),
              ),
            ),
            _urlBar(),
            SizedBox(
              height: mq.size.height * 0.4,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      OutlinedButton(onPressed: clearLog, child: const Text('Очистить лог')),
                      OutlinedButton(
                        onPressed: () => setState(() => _loader = true),
                        child: const Text('Показать прелоадер снова'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Expanded(child: Text('Задержать регистрацию хендлеров')),
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 0, label: Text('0')),
                          ButtonSegment(value: 1, label: Text('1с')),
                          ButtonSegment(value: 3, label: Text('3с')),
                        ],
                        selected: {_delaySec},
                        onSelectionChanged: (s) {
                          _delaySec = s.first;
                          _recreate();
                        },
                      ),
                    ],
                  ),
                  _toggle('getSafeAreaInsets reject', _safeAreaReject, (v) => _safeAreaReject = v),
                  _toggle('getSafeAreaInsets invalid ("garbage")', _safeAreaInvalid, (v) => _safeAreaInvalid = v),
                  _toggle('Без хендлеров', _noHandlers, (v) => _noHandlers = v),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _jsCtrl,
                          autocorrect: false,
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                          decoration: const InputDecoration(isDense: true, labelText: 'JS'),
                        ),
                      ),
                      TextButton(onPressed: _runJs, child: const Text('Выполнить')),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ValueListenableBuilder(
                    valueListenable: handlerCounts,
                    builder: (_, counts, _) => Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final e in counts.entries)
                          Chip(label: Text('${e.key}: ${e.value}'), visualDensity: VisualDensity.compact),
                      ],
                    ),
                  ),
                  const Divider(),
                  ValueListenableBuilder(
                    valueListenable: bridgeLog,
                    builder: (_, log, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final e in log.reversed)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: SelectableText(
                              '${e.prefix} $e',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                color: switch (e.level) {
                                  LogLevel.info => null,
                                  LogLevel.warn => Colors.orange.shade800,
                                  LogLevel.error => scheme.error,
                                },
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _toggle(String title, bool value, void Function(bool) set) {
    return SwitchListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      value: value,
      onChanged: (v) {
        set(v);
        _recreate();
      },
    );
  }
}
