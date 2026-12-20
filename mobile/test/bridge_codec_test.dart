import 'package:flexanatomy/features/anatomy/anatomy_bridge.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AnatomyBridge.parseEvent (incoming validation)', () {
    test('accepts a well-formed muscleSelected event', () {
      final event = AnatomyBridge.parseEvent(
        '{"type":"muscleSelected","muscleId":"biceps-brachii",'
        '"meshName":"muscle_biceps-brachii_l","multi":false}',
      );
      expect(event, isA<MuscleSelectedEvent>());
      expect((event as MuscleSelectedEvent).muscleId, 'biceps-brachii');
      expect(event.multi, isFalse);
    });

    test('accepts bridgeReady with capability flags', () {
      final event = AnatomyBridge.parseEvent(
        '{"type":"bridgeReady","version":"1.0","webgl2":true,"quality":"high"}',
      );
      expect(event, isA<BridgeReadyEvent>());
      expect((event as BridgeReadyEvent).webgl2, isTrue);
    });

    test('rejects unknown event types (allow-list)', () {
      expect(AnatomyBridge.parseEvent('{"type":"executeCode","cmd":"x"}'), isNull);
      expect(AnatomyBridge.parseEvent('{"type":"__proto__"}'), isNull);
    });

    test('rejects malformed JSON and non-objects', () {
      expect(AnatomyBridge.parseEvent('not json'), isNull);
      expect(AnatomyBridge.parseEvent('[1,2,3]'), isNull);
      expect(AnatomyBridge.parseEvent('{"type":42}'), isNull);
    });

    test('rejects oversized payloads (8 KB limit)', () {
      final big = '{"type":"muscleSelected","muscleId":"${'a' * 9000}"}';
      expect(AnatomyBridge.parseEvent(big), isNull);
    });

    test('rejects invalid muscleId formats', () {
      expect(
        AnatomyBridge.parseEvent('{"type":"muscleSelected","muscleId":""}'),
        isNull,
      );
      expect(
        AnatomyBridge.parseEvent(
          '{"type":"muscleSelected","muscleId":"${'x' * 100}"}',
        ),
        isNull,
      );
    });

    test('rejects invalid camera view values', () {
      expect(
        AnatomyBridge.parseEvent('{"type":"cameraChanged","view":"diagonal"}'),
        isNull,
      );
      expect(
        AnatomyBridge.parseEvent('{"type":"cameraChanged","view":"front"}'),
        isA<CameraChangedEvent>(),
      );
    });

    test('animationState sanitizes numeric fields', () {
      final event = AnatomyBridge.parseEvent(
        '{"type":"animationState","state":"playing","time":"bad","duration":-3,'
        '"clip":"squat"}',
      );
      expect(event, isA<AnimationStateEvent>());
      final anim = event as AnimationStateEvent;
      expect(anim.time, 0); // non-numeric → default
      expect(anim.duration, -3); // range checks live in the engine, not codec
    });
  });

  group('BridgeEvent dispatch coverage', () {
    const allowed = [
      'bridgeReady',
      'muscleSelected',
      'muscleDeselected',
      'selectionCleared',
      'cameraChanged',
      'animationState',
      'modelLoaded',
      'error',
      'fallback',
    ];

    test('every allow-listed type parses without throwing', () {
      for (final type in allowed) {
        final raw = switch (type) {
          'muscleSelected' || 'muscleDeselected' =>
            '{"type":"$type","muscleId":"quadriceps"}',
          'cameraChanged' => '{"type":"$type","view":"front"}',
          'animationState' =>
            '{"type":"$type","state":"idle","time":0,"duration":1,"clip":"c"}',
          'modelLoaded' => '{"type":"$type","kind":"anatomy"}',
          'error' => '{"type":"$type","code":"invalid_command","message":"m"}',
          'fallback' => '{"type":"$type","reason":"webgl_unavailable"}',
          'bridgeReady' => '{"type":"$type","webgl2":true,"quality":"low"}',
          _ => '{"type":"$type"}',
        };
        expect(AnatomyBridge.parseEvent(raw), isNotNull, reason: 'failed for $type');
      }
    });
  });
}
