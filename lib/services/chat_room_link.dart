/// Parses and builds shareable chat-room invite links.
class ChatRoomLink {
  const ChatRoomLink({
    required this.ip,
    required this.port,
    required this.code,
    this.name,
  });

  static const scheme = 'openvoice';
  static const legacyDefaultPort = 8080;

  final String ip;
  final int port;
  final String code;
  final String? name;

  bool get hasName => name != null && name!.trim().isNotEmpty;

  static bool _isValidIpv4(String value) {
    final parts = value.split('.');
    return parts.length == 4 &&
        parts.every(
          (part) =>
              part.isNotEmpty &&
              part.length <= 3 &&
              part == int.tryParse(part).toString() &&
              int.parse(part) >= 0 &&
              int.parse(part) <= 255,
        );
  }

  static bool _isValidCode(String value) =>
      RegExp(r'^[A-HJ-NP-Z2-9]{6}$').hasMatch(value);

  static ChatRoomLink? tryParse(String raw) {
    final input = raw.trim();
    if (input.isEmpty) return null;
    if (input.toLowerCase().startsWith('$scheme://')) {
      try {
        final uri = Uri.parse(input);
        final ip = uri.queryParameters['ip'] ?? '';
        final port = int.tryParse(uri.queryParameters['port'] ?? '');
        final code = (uri.queryParameters['code'] ?? '').trim().toUpperCase();
        final name = uri.queryParameters['name']?.trim();
        if (!_isValidIpv4(ip) || port == null || port < 1 || port > 65535 || !_isValidCode(code)) {
          return null;
        }
        return ChatRoomLink(
          ip: ip,
          port: port,
          code: code,
          name: name != null && name.isNotEmpty ? name : null,
        );
      } on FormatException {
        return null;
      }
    }
    final parts = input.split(':');
    if (parts.length != 2) return null;
    final ip = parts[0].trim();
    final code = parts[1].trim().toUpperCase();
    if (!_isValidIpv4(ip) || !_isValidCode(code)) return null;
    return ChatRoomLink(ip: ip, port: legacyDefaultPort, code: code);
  }

  ChatRoomLink withName(String newName) => ChatRoomLink(
    ip: ip,
    port: port,
    code: code,
    name: newName.trim().isEmpty ? name : newName.trim(),
  );

  String build() {
    final namePart = hasName ? '&name=${Uri.encodeComponent(name!)}' : '';
    return '$scheme://join?ip=$ip&port=$port&code=$code$namePart';
  }
}
