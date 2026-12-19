import 'dart:convert';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Flutter side of the validated JS bridge (docs/THREE_JS_ARCHITECTURE.md).
///
/// Security invariants enforced here:
///  * outgoing commands are built by this class only (no free-form JS);
///  * incoming events are schema-checked and size-limited (8 KB);
///  * the WebView may only load the bundled local asset (navigation locked);
///  * no secrets ever cross the bridge.
class AnatomyBridge {
  static const channelName = 'FlexAnatomyBridge';
  static const maxPayloadBytes = 8192;

  static const _allowedEventTypes = {
    'bridgeReady',
    'muscleSelected',
    'muscleDeselected',
    'selectionCleared',
    'cameraChanged',
    'animationState',
    'modelLoaded',
    'error',
    'fallback',
  };

  WebViewController? _controller;
  final List<String> _outbox = [];
  bool _ready = false;

  bool get isReady => _ready;

  /// Wire the controller once; replays any commands queued before readiness.
  void attach(WebViewController controller) {
    _controller = controller;
    if (_ready) _flush();
  }

  /// Called when the page signals bridgeReady.
  void markReady() {
    _ready = true;
    _flush();
  }

  void _flush() {
    final c = _controller;
    if (c == null) return;
    for (final cmd in _outbox) {
      c.runJavaScript('window.__flexReceive($cmd);');
    }
    _outbox.clear();
  }

  /// Send a typed command (serialized twice so it arrives as a JSON string).
  void send(Map<String, dynamic> command) {
    final json = jsonEncode(command);
    if (utf8.encode(json).length > maxPayloadBytes) {
      debugPrint('bridge: command dropped (payload too large)');
      return;
    }
    final c = _controller;
    if (c == null || !_ready) {
      _outbox.add(json);
      return;
    }
    c.runJavaScript('window.__flexReceive(${jsonEncode(json)});');
  }

  /// Parse + validate an event coming from JavaScript.
  /// Returns null when the message is malformed or oversized (and logs it).
  static BridgeEvent? parseEvent(String raw) {
    if (utf8.encode(raw).length > maxPayloadBytes) {
      debugPrint('bridge: rejected oversized event');
      return null;
    }
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return null;
      final type = json['type'];
      if (type is! String || !_allowedEventTypes.contains(type)) {
        debugPrint('bridge: rejected unknown event type "$type"');
        return null;
      }
      return BridgeEvent.fromJson(type, json);
    } catch (e) {
      debugPrint('bridge: rejected malformed event: $e');
      return null;
    }
  }

  /// Build a WebViewController with locked-down navigation.
  static WebViewController createController({
    required void Function(BridgeEvent event) onEvent,
  }) {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0A0C10))
      ..setNavigationDelegate(
        NavigationDelegate(
          // Only the bundled asset origin may load; block everything else.
          onNavigationRequest: (request) {
            final url = request.url;
            final allowed = url.startsWith('https://appassets.androidplatform.net') ||
                url.startsWith('about:blank') ||
                url.startsWith('data:') ||
                url.startsWith('file:///android_asset/') ||
                url == 'about:srcdoc';
            return allowed ? NavigationDecision.navigate : NavigationDecision.prevent;
          },
          onWebResourceError: (error) {
            debugPrint('bridge: web resource error ${error.errorCode} ${error.description}');
          },
        ),
      )
      ..addJavaScriptChannel(
        channelName,
        onMessageReceived: (message) {
          final event = parseEvent(message.message);
          if (event != null) onEvent(event);
        },
      );
    return controller;
  }
}

/// Typed bridge events (already validated).
sealed class BridgeEvent {
  const BridgeEvent(this.type);
  final String type;

  static BridgeEvent? fromJson(String type, Map<String, dynamic> json) {
    switch (type) {
      case 'bridgeReady':
        return BridgeReadyEvent(
          webgl2: json['webgl2'] as bool? ?? false,
          quality: json['quality'] as String? ?? 'standard',
        );
      case 'muscleSelected':
        final id = json['muscleId'];
        if (id is! String || id.isEmpty || id.length > 64) return null;
        return MuscleSelectedEvent(
          muscleId: id,
          meshName: json['meshName'] as String? ?? '',
          multi: json['multi'] as bool? ?? false,
        );
      case 'muscleDeselected':
        final id = json['muscleId'];
        if (id is! String) return null;
        return MuscleDeselectedEvent(muscleId: id);
      case 'selectionCleared':
        return const SelectionClearedEvent();
      case 'cameraChanged':
        final view = json['view'];
        if (view is! String || !const {'front', 'back', 'left', 'right'}.contains(view)) {
          return null;
        }
        return CameraChangedEvent(view: view);
      case 'animationState':
        return AnimationStateEvent(
          state: json['state'] as String? ?? 'idle',
          time: _numOrNull(json['time']) ?? 0,
          duration: _numOrNull(json['duration']) ?? 0,
          clip: json['clip'] as String? ?? '',
        );
      case 'modelLoaded':
        return ModelLoadedEvent(kind: json['kind'] as String? ?? 'anatomy');
      case 'error':
        return BridgeErrorEvent(
          code: json['code'] as String? ?? 'unknown',
          message: json['message'] as String? ?? '',
        );
      case 'fallback':
        return FallbackEvent(reason: json['reason'] as String? ?? 'unknown');
      default:
        return null;
    }
  }
}

final class BridgeReadyEvent extends BridgeEvent {
  const BridgeReadyEvent({required this.webgl2, required this.quality})
      : super('bridgeReady');
  final bool webgl2;
  final String quality;
}

final class MuscleSelectedEvent extends BridgeEvent {
  const MuscleSelectedEvent({
    required this.muscleId,
    required this.meshName,
    required this.multi,
  }) : super('muscleSelected');
  final String muscleId;
  final String meshName;
  final bool multi;
}

final class MuscleDeselectedEvent extends BridgeEvent {
  const MuscleDeselectedEvent({required this.muscleId}) : super('muscleDeselected');
  final String muscleId;
}

final class SelectionClearedEvent extends BridgeEvent {
  const SelectionClearedEvent() : super('selectionCleared');
}

final class CameraChangedEvent extends BridgeEvent {
  const CameraChangedEvent({required this.view}) : super('cameraChanged');
  final String view;
}

final class AnimationStateEvent extends BridgeEvent {
  const AnimationStateEvent({
    required this.state,
    required this.time,
    required this.duration,
    required this.clip,
  }) : super('animationState');
  final String state;
  final double time;
  final double duration;
  final String clip;
}

final class ModelLoadedEvent extends BridgeEvent {
  const ModelLoadedEvent({required this.kind}) : super('modelLoaded');
  final String kind;
}

final class BridgeErrorEvent extends BridgeEvent {
  const BridgeErrorEvent({required this.code, required this.message}) : super('error');
  final String code;
  final String message;
}

final class FallbackEvent extends BridgeEvent {
  const FallbackEvent({required this.reason}) : super('fallback');
  final String reason;
}

/// Lenient numeric parse: accepts nums and numeric strings (JS bridge may
/// deliver either); returns null otherwise.
double? _numOrNull(Object? v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}
