import 'package:flutter_test/flutter_test.dart';
import 'package:open_voice_app/services/chat_room_link.dart';

void main() {
  group('ChatRoomLink', () {
    test('builds and parses an invite link without room metadata', () {
      final link = ChatRoomLink(
        ip: '192.168.1.10',
        port: 8080,
        code: 'A7B9X2',
      ).build();

      final uri = Uri.parse(link);
      final parsed = ChatRoomLink.tryParse(link);

      expect(uri.toString(), startsWith('openvoice://join?'));
      expect(uri.queryParameters.keys, {'ip', 'port', 'code'});
      expect(parsed?.ip, '192.168.1.10');
      expect(parsed?.port, 8080);
      expect(parsed?.code, 'A7B9X2');
    });

    test('continues to parse legacy IP and room-code links', () {
      final parsed = ChatRoomLink.tryParse('192.168.1.10:A7B9X2');

      expect(parsed?.ip, '192.168.1.10');
      expect(parsed?.port, ChatRoomLink.legacyDefaultPort);
      expect(parsed?.code, 'A7B9X2');
    });
  });
}
