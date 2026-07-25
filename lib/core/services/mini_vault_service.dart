import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

import '../../domain/entities/card_entry.dart';
import 'clipboard_service.dart';

/// Launches and tears down the secure floating mini-vault overlay.
///
/// The overlay runs in its own engine (see `overlay/mini_vault_overlay.dart`).
/// This service, on the main isolate, owns: the permission gate, the one-time
/// payload hand-off, moving the app to the background, and — critically — the
/// only code path that can actually close the overlay (the overlay engine
/// can't close itself, so it messages us back).
class MiniVaultService {
  static const _channel =
      MethodChannel('com.melvinjjoseph.offlinepocket/overlay');

  static bool _active = false;

  static bool get isActive => _active;

  // NOTE: the main isolate deliberately never subscribes to
  // FlutterOverlayWindow.overlayListener. Doing so overrides the plugin's
  // native message handler on the shared channel and silently breaks
  // main->overlay data delivery (the payload never reaches the overlay). The
  // overlay closes itself via its own engine channel instead.

  /// True if "draw over other apps" is granted.
  static Future<bool> hasPermission() =>
      FlutterOverlayWindow.isPermissionGranted();

  /// Opens the system "draw over other apps" screen. Returns true if granted.
  static Future<bool> requestPermission() async =>
      (await FlutterOverlayWindow.requestPermission()) ?? false;

  /// Launch the overlay for [card]. Auto-copies the primary sensitive number
  /// to the clipboard first (done while the app is still foreground, so the
  /// write is reliable), then floats the overlay and backgrounds the app.
  static Future<void> launch(
    BuildContext context,
    CardEntry card, {
    required int clipboardSeconds,
  }) async {
    final fields = [
      for (final f in card.fields)
        {'k': f.key, 'v': f.value, 's': f.isSensitive},
    ];

    // Auto-copy the primary number: the first sensitive field that looks like
    // a long number, else the first sensitive field.
    final primary = card.fields
            .where((f) =>
                f.isSensitive &&
                f.value.replaceAll(RegExp(r'\D'), '').length >= 12)
            .firstOrNull ??
        card.fields.where((f) => f.isSensitive).firstOrNull;
    if (primary != null) {
      ClipboardService.copySensitive(
          primary.value.replaceAll(RegExp(r'[\s\-]'), ''));
    }

    final payload = jsonEncode({
      'label': card.label,
      'clipboardSeconds': clipboardSeconds,
      'fields': fields,
    });

    final dpr = MediaQuery.of(context).devicePixelRatio;
    final heightPx = ((72 + card.fields.length * 58 + 12) * dpr).round();

    await FlutterOverlayWindow.showOverlay(
      height: heightPx,
      width: WindowSize.matchParent,
      alignment: OverlayAlignment.topCenter,
      flag: OverlayFlag.defaultFlag,
      enableDrag: true,
      positionGravity: PositionGravity.none,
      overlayTitle: 'OfflinePocket',
      overlayContent: 'Mini-vault active — tap ✕ to close',
    );
    _active = true;

    // The overlay engine boots at app start and is already listening, but give
    // the freshly-shown view a beat before handing over the payload.
    await Future.delayed(const Duration(milliseconds: 250));
    await FlutterOverlayWindow.shareData(payload);

    // Drop the app to the background so the overlay sits over the user's other
    // app. Best-effort — not every launcher honors moveTaskToBack.
    try {
      await _channel.invokeMethod('moveToBackground');
    } catch (_) {}
  }

  /// Close the overlay and wipe the clipboard. Safe to call when nothing is
  /// showing. Invoked by the overlay's X button (via message) and by the app
  /// lock path.
  static Future<void> close() async {
    if (!_active) return;
    _active = false;
    Clipboard.setData(const ClipboardData(text: ''));
    try {
      await FlutterOverlayWindow.closeOverlay();
    } catch (_) {}
  }
}
