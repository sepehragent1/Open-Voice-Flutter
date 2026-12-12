import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../services/local_database_service.dart';
import '../services/signaling_service.dart';
import 'role_management_screen.dart';

class GroupInfoScreen extends StatefulWidget {
  const GroupInfoScreen({
    required this.groupName,
    required this.members,
    required this.isHost,
    required this.signaling,
    required this.database,
    this.roomCode,
    this.roomLink,
    this.description,
    this.avatar,
    super.key,
  });

  final String groupName;
  final String? description;
  final String? avatar;
  final String? roomCode;
  final String? roomLink;
  final bool isHost;
  final List<ChatRoomMember> members;
  final SignalingService signaling;
  final LocalDatabaseService database;

  static Future<void> open({
    required BuildContext context,
    required String groupName,
    required List<ChatRoomMember> members,
    required bool isHost,
    String? roomCode,
    String? roomLink,
    String? description,
    String? avatar,
  }) {
    final screen = GroupInfoScreen(
      groupName: groupName,
      description: description,
      avatar: avatar,
      roomCode: roomCode,
      roomLink: roomLink,
      isHost: isHost,
      members: members,
      signaling: context.read<SignalingService>(),
      database: context.read<LocalDatabaseService>(),
    );
    final screenSize = MediaQuery.sizeOf(context);
    if (screenSize.width > 800) {
      return showDialog<void>(
        context: context,
        barrierColor: Colors.black54,
        builder: (_) => BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Dialog(
            insetPadding: EdgeInsets.symmetric(
              horizontal: screenSize.width * 0.3,
              vertical: screenSize.height * 0.1,
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: screenSize.width * 0.4,
              height: screenSize.height * 0.8,
              child: screen,
            ),
          ),
        ),
      );
    }

    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (context, animation, secondaryAnimation) => screen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final slide =
              Tween<Offset>(
                begin: const Offset(0.08, 0),
                end: Offset.zero,
              ).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              );
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: slide, child: child),
          );
        },
      ),
    );
  }

  @override
  State<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends State<GroupInfoScreen> {
  late String _groupName;
  late String _description;
  late String? _avatar;
  late List<Map<String, dynamic>> _roles;
  late Map<String, String> _memberRoleIds;

  @override
  void initState() {
    super.initState();
    widget.signaling.addListener(_onSignalingChanged);
    _groupName = widget.groupName;
    _description = widget.description ?? '';
    _avatar = widget.avatar;
    final roomCode = widget.roomCode;
    _roles = roomCode == null ? [] : widget.database.getRoomRoles(roomCode);
    _memberRoleIds = roomCode == null
        ? {}
        : widget.database.getRoomMemberRoleAssignments(roomCode);
    if (roomCode != null && widget.isHost) {
      unawaited(_reloadRoleData(ensureDefault: true));
    }
  }

  @override
  void dispose() {
    widget.signaling.removeListener(_onSignalingChanged);
    super.dispose();
  }

  void _onSignalingChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _reloadRoleData({bool ensureDefault = false}) async {
    final roomCode = widget.roomCode;
    if (roomCode == null) return;
    try {
      if (ensureDefault) {
        await widget.database.ensureDefaultMemberRole(roomCode);
      }
      final roles = widget.database.getRoomRoles(roomCode);
      final assignments = widget.database.getRoomMemberRoleAssignments(
        roomCode,
      );
      if (mounted) {
        setState(() {
          _roles = roles;
          _memberRoleIds = assignments;
        });
      }
    } catch (error) {
      _showError(error);
    }
  }

  ImageProvider<Object>? get _avatarImage {
    final path = _avatar?.trim();
    if (path == null || path.isEmpty) return null;
    if (RegExp(
      r'^data:image/[^;]+;base64,',
      caseSensitive: false,
    ).hasMatch(path)) {
      final separator = path.indexOf(',');
      try {
        return MemoryImage(
          base64.decode(base64.normalize(path.substring(separator + 1))),
        );
      } on FormatException {
        return null;
      }
    }

    final uri = Uri.tryParse(path);
    if (uri == null) return null;
    if (uri.scheme == 'http' || uri.scheme == 'https') {
      return NetworkImage(uri.toString());
    }
    if (uri.scheme == 'file') return FileImage(File(uri.toFilePath()));
    if (uri.scheme.isEmpty || RegExp(r'^[A-Za-z]:[\\/]').hasMatch(path)) {
      return FileImage(File(path));
    }
    return null;
  }

  List<ChatRoomMember> get _uniqueMembers {
    final unique = <String, ChatRoomMember>{};
    final signaling = widget.signaling;
    final isLiveRoom =
        widget.roomCode != null &&
        signaling.chatRoomCode == widget.roomCode &&
        signaling.isHostOnline;
    final sourceMembers = isLiveRoom && signaling.chatRoomMembers.isNotEmpty
        ? signaling.chatRoomMembers
        : widget.members;
    for (final member in sourceMembers) {
      final userId = member.userId?.trim();
      final key = userId != null && userId.isNotEmpty
          ? userId
          : 'legacy:${member.name.trim().toLowerCase()}:${member.isHost}';
      final existing = unique[key];
      if (existing == null || (!existing.isHost && member.isHost)) {
        unique[key] = member;
      }
    }
    return unique.values.toList();
  }

  Future<void> _editText({
    required String title,
    required String initialValue,
    required bool allowEmpty,
    required int maxLines,
    required int maxLength,
    required Future<void> Function(String) save,
  }) async {
    final controller = TextEditingController(text: initialValue);
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: maxLines,
          maxLength: maxLength,
          textCapitalization: TextCapitalization.sentences,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppLocalizations.of(context)!.cancel),
          ),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              if (!allowEmpty && text.isEmpty) return;
              Navigator.pop(dialogContext, text);
            },
            child: Text(AppLocalizations.of(context)!.save),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null) return;
    try {
      await save(value);
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _saveMetadata({
    required String name,
    required String description,
    required String? avatar,
  }) async {
    final roomCode = widget.roomCode ?? widget.signaling.chatRoomCode;
    if (roomCode == null) {
      throw StateError('The group room code is not available.');
    }
    final isLiveHost =
        widget.signaling.isChatRoomHost &&
        widget.signaling.chatRoomCode == roomCode;
    if (isLiveHost) {
      await widget.signaling.updateChatRoomMetadata(
        name: name,
        description: description,
        avatar: avatar ?? '',
      );
    } else {
      final roomLink = widget.roomLink ?? widget.signaling.chatRoomLink;
      if (roomLink == null) {
        throw StateError('The saved group link is not available.');
      }
      await widget.database.updateRoomMetadata(
        roomId: roomCode,
        roomName: name,
        roomCode: roomCode,
        roomLink: roomLink,
        isHost: widget.isHost,
        description: description.trim().isEmpty ? null : description.trim(),
        avatar: avatar,
      );
    }
    if (mounted) {
      setState(() {
        _groupName = name;
        _description = description;
        _avatar = avatar;
      });
    }
  }

  Future<void> _pickAvatar() async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (image == null) return;
      final roomCode = widget.roomCode ?? widget.signaling.chatRoomCode;
      if (roomCode == null) {
        throw StateError('The group room code is not available.');
      }
      final extension = image.path.toLowerCase().endsWith('.png')
          ? '.png'
          : '.jpg';
      final supportDirectory = await getApplicationSupportDirectory();
      final avatarDirectory = Directory(
        '${supportDirectory.path}${Platform.pathSeparator}group_avatars',
      );
      await avatarDirectory.create(recursive: true);
      final target = File(
        '${avatarDirectory.path}${Platform.pathSeparator}'
        'avatar_${roomCode}_${DateTime.now().microsecondsSinceEpoch}$extension',
      );
      await File(image.path).copy(target.path);
      await _saveMetadata(
        name: _groupName,
        description: _description,
        avatar: target.path,
      );
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _assignRole(String userId, String selectedRoleId) async {
    final roomCode = widget.roomCode;
    if (roomCode == null) return;
    final roleId = selectedRoleId.isEmpty ? null : selectedRoleId;
    try {
      if (widget.signaling.isChatRoomHost &&
          widget.signaling.chatRoomCode == roomCode) {
        await widget.signaling.assignChatRoomMemberRole(
          userId: userId,
          roleId: roleId,
        );
      } else {
        await widget.database.assignRoomRole(
          roomCode: roomCode,
          userId: userId,
          roleId: roleId,
        );
      }
      if (!mounted) return;
      setState(() {
        if (roleId == null) {
          _memberRoleIds.remove(userId);
        } else {
          _memberRoleIds[userId] = roleId;
        }
      });
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _removeMember(ChatRoomMember member) async {
    final userId = member.userId;
    if (userId == null || userId.isEmpty) return;
    try {
      await widget.signaling.kickChatRoomMember(userId);
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _openRoleManagement() async {
    final roomCode = widget.roomCode;
    if (roomCode == null) return;
    await RoleManagementScreen.open(
      context: context,
      roomCode: roomCode,
      isHost: widget.isHost,
    );
    await _reloadRoleData();
  }

  Future<void> _assignMemberRole(ChatRoomMember member) async {
    final userId = member.userId?.trim();
    if (userId == null || userId.isEmpty || _roles.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final roleId = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(l10n.assignRole),
        children: [
          for (final role in _roles)
            SimpleDialogOption(
              onPressed: () =>
                  Navigator.pop(dialogContext, role['roleId'] as String),
              child: Text(role['roleName'] as String),
            ),
        ],
      ),
    );
    if (roleId != null) await _assignRole(userId, roleId);
  }

  Future<void> _showMemberActions(
    ChatRoomMember member, {
    Offset? globalPosition,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final userId = member.userId?.trim();
    final canAssign =
        widget.isHost &&
        widget.roomCode != null &&
        userId != null &&
        userId.isNotEmpty &&
        userId != widget.signaling.userId;
    final canRemove =
        !member.isHost &&
        userId != null &&
        userId.isNotEmpty &&
        userId != widget.signaling.userId &&
        (widget.isHost ||
            (widget.roomCode != null &&
                widget.signaling.canDeleteChatRoomMembers(widget.roomCode!)));
    if (!canAssign && !canRemove) return;

    String? action;
    if (globalPosition != null) {
      final screenSize = MediaQuery.sizeOf(context);
      action = await showMenu<String>(
        context: context,
        position: RelativeRect.fromLTRB(
          globalPosition.dx,
          globalPosition.dy,
          screenSize.width - globalPosition.dx,
          screenSize.height - globalPosition.dy,
        ),
        items: [
          if (canRemove)
            PopupMenuItem(value: 'remove', child: Text(l10n.deleteMember)),
          if (canAssign)
            PopupMenuItem(value: 'assign', child: Text(l10n.assignRole)),
        ],
      );
    } else {
      action = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (sheetContext) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (canRemove)
                ListTile(
                  leading: const Icon(Icons.person_remove_alt_1),
                  title: Text(l10n.deleteMember),
                  onTap: () => Navigator.pop(sheetContext, 'remove'),
                ),
              if (canAssign)
                ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: Text(l10n.assignRole),
                  onTap: () => Navigator.pop(sheetContext, 'assign'),
                ),
            ],
          ),
        ),
      );
    }

    if (!mounted) return;
    if (action == 'remove') {
      await _removeMember(member);
    } else if (action == 'assign') {
      await _assignMemberRole(member);
    }
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context)!.requestFailed('$error')),
      ),
    );
  }

  Widget _editButton({
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    if (!widget.isHost) return const SizedBox.shrink();
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: const Icon(Icons.edit, size: 18),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _memberBadge(BuildContext context, ChatRoomMember member) {
    final color = member.isHost
        ? Colors.lightGreenAccent
        : Colors.lightBlueAccent;
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.22), blurRadius: 8),
        ],
      ),
      child: Text(
        member.isHost ? l10n.groupHost : l10n.groupMember,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _memberTile(ChatRoomMember member) {
    final userId = member.userId?.trim();
    final assignedRoleId = userId == null ? null : _memberRoleIds[userId];
    final assignedRole = _roles
        .where((role) => role['roleId'] == assignedRoleId)
        .firstOrNull;
    final assignedRoleName = assignedRole?['roleName'] ?? member.roleName;
    final assignedRoleColor = assignedRole?['color'] ?? member.roleColor;
    final key = userId != null && userId.isNotEmpty
        ? userId
        : 'legacy:${member.name.trim().toLowerCase()}:${member.isHost}';

    return KeyedSubtree(
      key: ValueKey<String>(key),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapUp: MediaQuery.sizeOf(context).width > 800
            ? (details) => _showMemberActions(
                member,
                globalPosition: details.globalPosition,
              )
            : null,
        onLongPress: MediaQuery.sizeOf(context).width <= 800
            ? () => _showMemberActions(member)
            : null,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            child: Icon(
              member.isHost ? Icons.workspace_premium_rounded : Icons.person,
            ),
          ),
          title: Text(
            member.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: assignedRoleName is String
              ? Text(
                  assignedRoleName,
                  style: TextStyle(
                    color: assignedRoleColor is int
                        ? Color(assignedRoleColor)
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                )
              : null,
          trailing: _memberBadge(context, member),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final avatarImage = _avatarImage;
    final descriptionAlignment = Directionality.of(context) == TextDirection.rtl
        ? TextAlign.right
        : TextAlign.left;
    final uniqueMembers = _uniqueMembers;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          Navigator.of(context).maybePop();
        },
      },
      child: Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: Text(l10n.groupInfo),
          backgroundColor: colorScheme.surface,
          scrolledUnderElevation: 0,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Center(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CircleAvatar(
                      radius: 56,
                      backgroundImage: avatarImage,
                      child: avatarImage == null
                          ? const Icon(Icons.groups_rounded, size: 48)
                          : null,
                    ),
                    if (widget.isHost)
                      Positioned(
                        right: -4,
                        bottom: -4,
                        child: Material(
                          color: colorScheme.surfaceContainerHighest,
                          shape: const CircleBorder(),
                          child: IconButton(
                            tooltip: l10n.editGroupInfo,
                            onPressed: _pickAvatar,
                            icon: const Icon(Icons.edit, size: 18),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      _groupName,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  _editButton(
                    tooltip: l10n.groupName,
                    onPressed: () => _editText(
                      title: l10n.groupName,
                      initialValue: _groupName,
                      allowEmpty: false,
                      maxLines: 1,
                      maxLength: 80,
                      save: (value) => _saveMetadata(
                        name: value,
                        description: _description,
                        avatar: _avatar,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      _description.trim().isNotEmpty
                          ? _description.trim()
                          : l10n.noGroupDescription,
                      textAlign: descriptionAlignment,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                  _editButton(
                    tooltip: l10n.groupDescription,
                    onPressed: () => _editText(
                      title: l10n.groupDescription,
                      initialValue: _description,
                      allowEmpty: true,
                      maxLines: 4,
                      maxLength: 1000,
                      save: (value) => _saveMetadata(
                        name: _groupName,
                        description: value,
                        avatar: _avatar,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(),
              if (widget.isHost && widget.roomCode != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.admin_panel_settings_outlined),
                  title: Text(l10n.roleManagement),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _openRoleManagement,
                ),
              if (widget.isHost && widget.roomCode != null) const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  l10n.groupMembers,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              if (uniqueMembers.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    l10n.noGroupMembers,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colorScheme.onSurfaceVariant),
                  ),
                )
              else
                for (final member in uniqueMembers) _memberTile(member),
            ],
          ),
        ),
      ),
    );
  }
}
