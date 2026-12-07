import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../presentation/theme/app_theme.dart';

/// Root widget for the secure floating mini-vault. Run in a SEPARATE Flutter
/// engine/isolate by flutter_overlay_window (via the `overlayMain` entry point
/// in `main.dart`) — it shares no state, providers, or database handle with the
/// main app. It only ever receives a one-time, transient payload of
/// already-decrypted field values over the overlay message channel
/// (PRD §4: it must never touch SQLCipher).
class MiniVaultOverlayApp extends StatelessWidget {
  const MiniVaultOverlayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      // The overlay window is transparent; the panel paints its own surface.
      theme: AppTheme.dark,
      home: const Scaffold(
        backgroundColor: Colors.transparent,
        body: _MiniVault(),
      ),
    );
  }
}

/// One field row's data, as delivered in the payload.
class _Field {
  const _Field(this.key, this.value, this.sensitive);
  final String key;
  final String value;
  final bool sensitive;
}

class _MiniVault extends StatefulWidget {
  const _MiniVault();

  @override
  State<_MiniVault> createState() => _MiniVaultState();
}

class _MiniVaultState extends State<_MiniVault> {
  String _label = 'Card';
  String? _bankLogo;
  List<_Field> _fields = const [];

  /// Keys currently revealed in plaintext, each with a timer that re-masks
  /// after 10 seconds.
  final Map<String, Timer> _revealTimers = {};
  final Set<String> _revealed = {};

  /// Key showing a transient "copied" confirmation.
  String? _justCopied;
  Timer? _copiedTimer;

  /// Auto-clear timer for whatever sensitive value this overlay last copied.
  Timer? _clipboardTimer;
  int _clipboardSeconds = 45;

  StreamSubscription? _sub;

  /// The overlay engine's own method channel (OverlayService). Used to close
  /// from within the overlay — the plugin's public closeOverlay() only works
  /// from the main isolate.
  static const _overlayControl = MethodChannel('x-slayer/overlay');

  @override
  void initState() {
    super.initState();
    _sub = FlutterOverlayWindow.overlayListener.listen(_onData);
  }

  void _onData(dynamic event) {
    // The main app sends the payload as a JSON string.
    if (event is! String) return;
    try {
      final map = jsonDecode(event) as Map<String, dynamic>;
      final fields = (map['fields'] as List<dynamic>? ?? [])
          .map((f) => _Field(
                (f as Map<String, dynamic>)['k'] as String,
                f['v'] as String,
                f['s'] as bool? ?? false,
              ))
          .toList();
      setState(() {
        _label = map['label'] as String? ?? 'Card';
        _bankLogo = map['bankLogo'] as String?;
        _clipboardSeconds = map['clipboardSeconds'] as int? ?? 45;
        _fields = fields;
      });
    } catch (_) {
      // Malformed payload — ignore rather than crash the overlay.
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _copiedTimer?.cancel();
    _clipboardTimer?.cancel();
    for (final t in _revealTimers.values) {
      t.cancel();
    }
    super.dispose();
  }

  void _toggleReveal(String key) {
    setState(() {
      if (_revealed.contains(key)) {
        _revealed.remove(key);
        _revealTimers.remove(key)?.cancel();
      } else {
        _revealed.add(key);
        _revealTimers[key]?.cancel();
        _revealTimers[key] = Timer(const Duration(seconds: 10), () {
          if (!mounted) return;
          setState(() => _revealed.remove(key));
        });
      }
    });
  }

  Future<void> _setClipboard(String text) =>
      _overlayControl.invokeMethod('setClipboard', {'text': text});

  Future<void> _copy(_Field field) async {
    await _setClipboard(field.value);
    // Only sensitive values get the auto-clear treatment.
    if (field.sensitive) {
      _clipboardTimer?.cancel();
      _clipboardTimer = Timer(Duration(seconds: _clipboardSeconds), () {
        _setClipboard('');
      });
    }
    setState(() => _justCopied = field.key);
    _copiedTimer?.cancel();
    _copiedTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _justCopied = null);
    });
  }

  Future<void> _close() async {
    _clipboardTimer?.cancel();
    // Wipe any sensitive copy before the service goes away.
    await _setClipboard('');
    // Stop the overlay service directly on its own engine channel.
    await _overlayControl.invokeMethod('close');
  }

  @override
  Widget build(BuildContext context) {
    final neon = context.neon;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
        child: Material(
          color: Colors.transparent,
          child: Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: neon.accent.withValues(alpha: 0.4)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.55),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
                ...neon.glowShadow(strength: 0.5),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header — doubles as the drag grip.
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                  decoration: BoxDecoration(
                    border: Border(
                        bottom: BorderSide(
                            color: neon.panelBorder.withValues(alpha: 0.6))),
                  ),
                  child: Row(
                    children: [
                      if (_bankLogo != null)
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                              color: Colors.white, shape: BoxShape.circle),
                          child: SvgPicture.asset(_bankLogo!,
                              width: 18, height: 18),
                        )
                      else
                        Icon(Icons.credit_card, size: 18, color: neon.accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(_label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleSmall
                                ?.copyWith(color: scheme.onSurface)),
                      ),
                      _iconBtn(Icons.close, _close, tooltip: 'Close'),
                    ],
                  ),
                ),
                if (_fields.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text('Loading…', style: text.labelSmall),
                  )
                else
                  for (final f in _fields) _row(f),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(_Field f) {
    final neon = context.neon;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final revealed = _revealed.contains(f.key);
    final display = f.sensitive && !revealed ? _mask(f.value) : f.value;
    final copied = _justCopied == f.key;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(f.key.toUpperCase(),
                    style: text.labelSmall
                        ?.copyWith(color: scheme.onSurfaceVariant, fontSize: 10)),
                const SizedBox(height: 1),
                Text(display,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 15,
                      letterSpacing: 1,
                      color: scheme.onSurface,
                    )),
              ],
            ),
          ),
          if (f.sensitive)
            _iconBtn(revealed ? Icons.visibility_off : Icons.visibility,
                () => _toggleReveal(f.key),
                tooltip: revealed ? 'Hide' : 'Reveal'),
          _iconBtn(copied ? Icons.check : Icons.copy, () => _copy(f),
              tooltip: 'Copy',
              color: copied ? neon.accent : null),
        ],
      ),
    );
  }

  Widget _iconBtn(IconData icon, VoidCallback onTap,
      {String? tooltip, Color? color}) {
    final scheme = Theme.of(context).colorScheme;
    return InkResponse(
      onTap: onTap,
      radius: 22,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Icon(icon, size: 20, color: color ?? scheme.onSurfaceVariant),
      ),
    );
  }

  /// Local masking — the overlay never imports the main app's card logic.
  /// Shows at most the last 4 characters of a value.
  static String _mask(String value) {
    final digits = value.replaceAll(RegExp(r'[\s\-]'), '');
    if (digits.length >= 12) {
      return '•••• •••• •••• ${digits.substring(digits.length - 4)}';
    }
    if (value.length <= 4) return '•' * value.length;
    return '${'•' * (value.length - 4)}${value.substring(value.length - 4)}';
  }
}
