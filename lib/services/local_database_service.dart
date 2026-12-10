import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:hive_ce/hive.dart';
import 'package:path_provider/path_provider.dart';

class LocalDatabaseService {
  static const _roomsBoxName = 'chat_rooms';
  Box<Map>? _roomsBox;

  Future<void> initialize() async {
    if (!kIsWeb) {
      final dir = await getApplicationSupportDirectory();
      Hive.init(dir.path);
    }
    _roomsBox = await Hive.openBox<Map>(_roomsBoxName);
  }

  Future<void> upsertRoom({
    required String roomId,
    required String roomName,
    required String roomCode,
    required String roomLink,
    required bool isHost,
    String? description,
    String? avatar,
    String? lastMessage,
  }) async {
    final box = _roomsBox;
    if (box == null) return;
    final existing = box.get(roomId);
    await box.put(roomId, {
      'roomId': roomId,
      'roomName': roomName,
      'roomCode': roomCode,
      'roomLink': roomLink,
      'isHost': isHost,
      'description': description ?? existing?['description'],
      'avatar': avatar ?? existing?['avatar'],
      'lastMessage': lastMessage ?? existing?['lastMessage'],
      'createdAt': existing?['createdAt'] ?? DateTime.now().toIso8601String(),
      'updatedAt': DateTime.now().toIso8601String(),
    });
  }

  Future<void> updateRoomMetadata({
    required String roomId,
    required String roomName,
    required String roomCode,
    required String roomLink,
    required bool isHost,
    required String? description,
    required String? avatar,
  }) async {
    final box = _roomsBox;
    if (box == null) {
      throw StateError('The local chat database is not initialized.');
    }
    final existing = box.get(roomId);
    await box.put(roomId, {
      'roomId': roomId,
      'roomName': roomName,
      'roomCode': roomCode,
      'roomLink': roomLink,
      'isHost': isHost,
      'description': description,
      'avatar': avatar,
      'lastMessage': existing?['lastMessage'],
      'createdAt': existing?['createdAt'] ?? DateTime.now().toIso8601String(),
      'updatedAt': DateTime.now().toIso8601String(),
    });
  }

  List<Map<String, dynamic>> getAllRooms() {
    final box = _roomsBox;
    if (box == null) return const [];
    final rooms = box.values
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList();
    rooms.sort(
      (a, b) => (b['updatedAt'] as String? ?? '').compareTo(
        a['updatedAt'] as String? ?? '',
      ),
    );
    return rooms;
  }

  Future<void> deleteRoom(String roomId) async {
    await _roomsBox?.delete(roomId);
  }

  static Future<bool> isHostReachable(
    String host,
    int port, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    if (host.isEmpty) return false;
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = timeout;
      final request = await client
          .getUrl(Uri(scheme: 'http', host: host, port: port, path: '/'))
          .timeout(timeout);
      final response = await request.close().timeout(timeout);
      await response.drain<void>().timeout(timeout);
      return true;
    } catch (_) {
      return false;
    } finally {
      client?.close(force: true);
    }
  }
}
