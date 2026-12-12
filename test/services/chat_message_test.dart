import 'package:flutter_test/flutter_test.dart';
import 'package:open_voice_app/services/signaling_service.dart';

void main() {
  group('ChatMessage reply metadata', () {
    test('preserves the reply target through JSON serialization', () {
      final message = ChatMessage(
        id: 'message-2',
        senderName: 'Alex',
        text: 'I agree',
        timestamp: DateTime.utc(2025, 1, 2, 3, 4),
        senderUserId: '00000000-0000-4000-8000-000000000002',
        repliedToMessageId: 'message-1',
        repliedToUserId: '00000000-0000-4000-8000-000000000001',
        repliedToSenderName: 'Sam',
        repliedToText: 'Should we start now?',
      );

      final restored = ChatMessage.fromJson(message.toJson());

      expect(restored.repliedToMessageId, 'message-1');
      expect(restored.senderUserId, '00000000-0000-4000-8000-000000000002');
      expect(restored.repliedToUserId, '00000000-0000-4000-8000-000000000001');
      expect(restored.repliedToSenderName, 'Sam');
      expect(restored.repliedToText, 'Should we start now?');
    });

    test('accepts saved messages without reply metadata', () {
      final restored = ChatMessage.fromJson({
        'id': 'message-1',
        'senderName': 'Sam',
        'text': 'Hello',
        'timestamp': DateTime.utc(2025, 1, 2, 3, 4).toIso8601String(),
      });

      expect(restored.repliedToMessageId, isNull);
      expect(restored.senderUserId, isNull);
      expect(restored.repliedToUserId, isNull);
      expect(restored.repliedToSenderName, isNull);
      expect(restored.repliedToText, isNull);
    });

    test('preserves voice attachment metadata through JSON serialization', () {
      final message = ChatMessage(
        id: 'voice-message-1',
        senderName: 'Alex',
        text: 'Voice message',
        timestamp: DateTime.utc(2025, 1, 2, 3, 4),
        messageType: ChatMessageType.voice,
        voiceId: '00000000-0000-4000-8000-000000000003',
        voiceDurationMs: 12000,
        voiceUrl: '/voice/A7B9X2/00000000-0000-4000-8000-000000000003',
      );

      final restored = ChatMessage.fromJson(message.toJson());

      expect(restored.messageType, ChatMessageType.voice);
      expect(restored.voiceId, message.voiceId);
      expect(restored.voiceDurationMs, 12000);
      expect(restored.voiceUrl, message.voiceUrl);
    });
  });
}
