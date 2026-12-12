import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:hive_ce/hive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class LocalDatabaseService {
  static const _roomsBoxName = 'chat_rooms';
  static const _roomRolesBoxName = 'room_roles';
  static const _roomMemberRolesBoxName = 'room_member_roles';
  Box<Map>? _roomsBox;
  Box<Map>? _roomRolesBox;
  Box<Map>? _roomMemberRolesBox;

  Future<void> initialize() async {
    if (!kIsWeb) {
      final dir = await getApplicationSupportDirectory();
      Hive.init(dir.path);
    }
    _roomsBox = await Hive.openBox<Map>(_roomsBoxName);
    _roomRolesBox = await Hive.openBox<Map>(_roomRolesBoxName);
    _roomMemberRolesBox = await Hive.openBox<Map>(_roomMemberRolesBoxName);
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
    List<String>? bannedUserIds,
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
      'unreadCount': existing?['unreadCount'] ?? 0,
      'isKicked': existing?['isKicked'] == true,
      'bannedUserIds': _normalizedIds(
        bannedUserIds ?? existing?['bannedUserIds'],
      ),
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
      'unreadCount': existing?['unreadCount'] ?? 0,
      'isKicked': existing?['isKicked'] == true,
      'bannedUserIds': _normalizedIds(existing?['bannedUserIds']),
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
    await _deleteRowsForRoom(_roomRolesBox, roomId);
    await _deleteRowsForRoom(_roomMemberRolesBox, roomId);
  }

  Future<void> _deleteRowsForRoom(Box<Map>? box, String roomCode) async {
    if (box == null) return;
    final keys = box.keys
        .where((key) => box.get(key)?['roomCode'] == roomCode)
        .toList();
    await box.deleteAll(keys);
  }

  Future<void> upsertRoomRole({
    required String roomCode,
    required String roleId,
    required String roleName,
    required int color,
    required bool canCopyLink,
    required bool canDeleteMembers,
  }) async {
    final box = _roomRolesBox;
    if (box == null) {
      throw StateError('The local chat database is not initialized.');
    }
    if (roomCode.trim().isEmpty || roleId.trim().isEmpty) {
      throw ArgumentError('Room code and role ID must not be empty.');
    }
    await box.put('$roomCode:$roleId', {
      'roomCode': roomCode,
      'roleId': roleId,
      'roleName': roleName,
      'color': color,
      'canCopyLink': canCopyLink,
      'canDeleteMembers': canDeleteMembers,
    });
  }

  Future<Map<String, dynamic>> ensureDefaultMemberRole(String roomCode) async {
    final existing = getRoomRoles(roomCode)
        .where(
          (role) =>
              (role['roleName'] as String? ?? '').trim().toLowerCase() ==
              'member',
        )
        .firstOrNull;
    if (existing != null) return existing;

    final role = <String, dynamic>{
      'roomCode': roomCode,
      'roleId': const Uuid().v4(),
      'roleName': 'Member',
      'color': 0xFF40C4FF,
      'canCopyLink': false,
      'canDeleteMembers': false,
    };
    await upsertRoomRole(
      roomCode: roomCode,
      roleId: role['roleId'] as String,
      roleName: role['roleName'] as String,
      color: role['color'] as int,
      canCopyLink: false,
      canDeleteMembers: false,
    );
    return role;
  }

  List<Map<String, dynamic>> getRoomRoles(String roomCode) {
    final box = _roomRolesBox;
    if (box == null) return const [];
    return box.values
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .where((role) => role['roomCode'] == roomCode)
        .toList();
  }

  Map<String, dynamic>? getRoomRole(String roomCode, String roleId) {
    final role = _roomRolesBox?.get('$roomCode:$roleId');
    return role == null ? null : Map<String, dynamic>.from(role);
  }

  Future<void> deleteRoomRole({
    required String roomCode,
    required String roleId,
  }) async {
    final roles = _roomRolesBox;
    final assignments = _roomMemberRolesBox;
    await roles?.delete('$roomCode:$roleId');
    if (assignments == null) return;
    final keys = assignments.keys.where((key) {
      final assignment = assignments.get(key);
      return assignment?['roomCode'] == roomCode &&
          assignment?['roleId'] == roleId;
    }).toList();
    await assignments.deleteAll(keys);
  }

  Future<void> assignRoomRole({
    required String roomCode,
    required String userId,
    required String? roleId,
  }) async {
    final box = _roomMemberRolesBox;
    if (box == null) {
      throw StateError('The local chat database is not initialized.');
    }
    if (roomCode.trim().isEmpty || userId.trim().isEmpty) {
      throw ArgumentError('Room code and user ID must not be empty.');
    }
    if (roleId == null) {
      await box.delete('$roomCode:$userId');
      return;
    }
    if (!getRoomRoles(roomCode).any((role) => role['roleId'] == roleId)) {
      throw ArgumentError.value(roleId, 'roleId', 'Role does not exist.');
    }
    await box.put('$roomCode:$userId', {
      'roomCode': roomCode,
      'userId': userId,
      'roleId': roleId,
    });
  }

  Map<String, String> getRoomMemberRoleAssignments(String roomCode) {
    final box = _roomMemberRolesBox;
    if (box == null) return const {};
    return Map<String, String>.fromEntries(
      box.values
          .whereType<Map>()
          .where((entry) {
            return entry['roomCode'] == roomCode &&
                entry['userId'] is String &&
                entry['roleId'] is String;
          })
          .map(
            (entry) =>
                MapEntry(entry['userId'] as String, entry['roleId'] as String),
          ),
    );
  }

  bool canCopyRoomLink({required String roomCode, required String userId}) =>
      _hasRoomPermission(
        roomCode: roomCode,
        userId: userId,
        permission: 'canCopyLink',
      );

  bool canDeleteRoomMembers({
    required String roomCode,
    required String userId,
  }) => _hasRoomPermission(
    roomCode: roomCode,
    userId: userId,
    permission: 'canDeleteMembers',
  );

  bool _hasRoomPermission({
    required String roomCode,
    required String userId,
    required String permission,
  }) {
    final roleId = getRoomMemberRoleAssignments(roomCode)[userId];
    if (roleId == null) return false;
    return getRoomRole(roomCode, roleId)?[permission] == true;
  }

  List<String> bannedUserIdsForRoom(String roomId) =>
      _normalizedIds(_roomsBox?.get(roomId)?['bannedUserIds']);

  bool isRoomKicked(String roomId) =>
      _roomsBox?.get(roomId)?['isKicked'] == true;

  Future<void> setRoomKicked({
    required String roomId,
    required bool isKicked,
  }) async {
    final box = _roomsBox;
    if (box == null) {
      throw StateError('The local chat database is not initialized.');
    }
    final existing = box.get(roomId);
    if (existing == null) {
      throw StateError('The saved room was not found.');
    }
    final updated = Map<dynamic, dynamic>.from(existing)
      ..['isKicked'] = isKicked
      ..['updatedAt'] = DateTime.now().toIso8601String();
    await box.put(roomId, updated);
  }

  Future<void> updateRoomBannedUserIds({
    required String roomId,
    required List<String> bannedUserIds,
  }) async {
    final box = _roomsBox;
    if (box == null) {
      throw StateError('The local chat database is not initialized.');
    }
    final existing = box.get(roomId);
    if (existing == null) return;
    final updated = Map<dynamic, dynamic>.from(existing)
      ..['bannedUserIds'] = _normalizedIds(bannedUserIds)
      ..['updatedAt'] = DateTime.now().toIso8601String();
    await box.put(roomId, updated);
  }

  List<String> _normalizedIds(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<String>()
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
  }

  int unreadCountForRoom(String roomId) {
    final value = _roomsBox?.get(roomId)?['unreadCount'];
    return value is int && value > 0 ? value : 0;
  }

  Future<void> recordRoomMessage({
    required String roomId,
    required String lastMessage,
    required bool incrementUnread,
  }) async {
    await recordRoomMessages(
      roomId: roomId,
      lastMessage: lastMessage,
      unreadIncrement: incrementUnread ? 1 : 0,
    );
  }

  Future<void> recordRoomMessages({
    required String roomId,
    required String lastMessage,
    required int unreadIncrement,
  }) async {
    if (unreadIncrement < 0) {
      throw ArgumentError.value(
        unreadIncrement,
        'unreadIncrement',
        'Must not be negative.',
      );
    }
    final box = _roomsBox;
    if (box == null) {
      throw StateError('The local chat database is not initialized.');
    }
    final existing = box.get(roomId);
    if (existing == null) return;
    final updated = Map<dynamic, dynamic>.from(existing)
      ..['lastMessage'] = lastMessage
      ..['unreadCount'] =
          (existing['unreadCount'] is int
              ? existing['unreadCount'] as int
              : 0) +
          unreadIncrement
      ..['updatedAt'] = DateTime.now().toIso8601String();
    await box.put(roomId, updated);
  }

  Future<void> clearUnreadCount(String roomId) async {
    final box = _roomsBox;
    if (box == null) {
      throw StateError('The local chat database is not initialized.');
    }
    final existing = box.get(roomId);
    if (existing == null) return;
    final updated = Map<dynamic, dynamic>.from(existing)
      ..['unreadCount'] = 0
      ..['updatedAt'] = DateTime.now().toIso8601String();
    await box.put(roomId, updated);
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
