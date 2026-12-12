import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_localizations.dart';
import '../services/local_database_service.dart';
import '../services/signaling_service.dart';

class RoleManagementScreen extends StatefulWidget {
  const RoleManagementScreen({
    required this.roomCode,
    required this.isHost,
    required this.database,
    required this.signaling,
    super.key,
  });

  final String roomCode;
  final bool isHost;
  final LocalDatabaseService database;
  final SignalingService signaling;

  static Future<void> open({
    required BuildContext context,
    required String roomCode,
    required bool isHost,
  }) {
    final screen = RoleManagementScreen(
      roomCode: roomCode,
      isHost: isHost,
      database: context.read<LocalDatabaseService>(),
      signaling: context.read<SignalingService>(),
    );
    final size = MediaQuery.sizeOf(context);
    if (size.width > 800) {
      return showDialog<void>(
        context: context,
        barrierColor: Colors.black54,
        builder: (_) => BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Dialog(
            insetPadding: EdgeInsets.symmetric(
              horizontal: size.width * 0.3,
              vertical: size.height * 0.1,
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: size.width * 0.4,
              height: size.height * 0.8,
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
  State<RoleManagementScreen> createState() => _RoleManagementScreenState();
}

class _RoleManagementScreenState extends State<RoleManagementScreen> {
  static const _colors = [
    Colors.lightGreenAccent,
    Colors.lightBlueAccent,
    Colors.amberAccent,
    Colors.orangeAccent,
    Colors.pinkAccent,
    Colors.purpleAccent,
    Colors.cyanAccent,
    Colors.redAccent,
  ];

  List<Map<String, dynamic>> _roles = const [];

  @override
  void initState() {
    super.initState();
    widget.signaling.addListener(_onSignalingChanged);
    _reloadRoles();
  }

  @override
  void dispose() {
    widget.signaling.removeListener(_onSignalingChanged);
    super.dispose();
  }

  void _onSignalingChanged() {
    if (mounted &&
        widget.signaling.isChatRoomHost &&
        widget.signaling.chatRoomCode == widget.roomCode) {
      _reloadRoles();
    }
  }

  Future<void> _reloadRoles() async {
    await widget.database.ensureDefaultMemberRole(widget.roomCode);
    final roles = widget.database.getRoomRoles(widget.roomCode);
    if (mounted) setState(() => _roles = roles);
  }

  bool _isDefaultRole(Map<String, dynamic> role) =>
      (role['roleName'] as String? ?? '').trim().toLowerCase() == 'member';

  Future<void> _editRole({Map<String, dynamic>? role}) async {
    final isDefault = role != null && _isDefaultRole(role);
    final draft = await showDialog<_RoleDraft>(
      context: context,
      builder: (_) => _RoleEditorDialog(
        title: role == null
            ? AppLocalizations.of(context)!.createNewRole
            : AppLocalizations.of(context)!.editRole,
        initialName: role?['roleName'] as String? ?? '',
        initialColor: Color(role?['color'] as int? ?? _colors.first.toARGB32()),
        canCopyLink: role?['canCopyLink'] as bool? ?? false,
        canDeleteMembers: role?['canDeleteMembers'] as bool? ?? false,
        lockName: isDefault,
      ),
    );
    if (draft == null) return;

    final roleId = role?['roleId'] as String? ?? const Uuid().v4();
    final roleName = isDefault ? 'Member' : draft.name.trim();
    if (_roles.any(
      (existing) =>
          existing['roleId'] != roleId &&
          (existing['roleName'] as String? ?? '').trim().toLowerCase() ==
              roleName.toLowerCase(),
    )) {
      _showError(StateError('A role with that name already exists.'));
      return;
    }

    try {
      final isLiveHost =
          widget.signaling.isChatRoomHost &&
          widget.signaling.chatRoomCode == widget.roomCode;
      if (isLiveHost) {
        await widget.signaling.saveChatRoomRole(
          roleId: roleId,
          roleName: roleName,
          color: draft.color.toARGB32(),
          canCopyLink: draft.canCopyLink,
          canDeleteMembers: draft.canDeleteMembers,
        );
      } else {
        await widget.database.upsertRoomRole(
          roomCode: widget.roomCode,
          roleId: roleId,
          roleName: roleName,
          color: draft.color.toARGB32(),
          canCopyLink: draft.canCopyLink,
          canDeleteMembers: draft.canDeleteMembers,
        );
      }
      await _reloadRoles();
    } catch (error) {
      _showError(error);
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

  String _permissionSummary(Map<String, dynamic> role) {
    final l10n = AppLocalizations.of(context)!;
    final permissions = <String>[
      if (role['canCopyLink'] == true) l10n.accessGroupLink,
      if (role['canDeleteMembers'] == true) l10n.deleteMembers,
    ];
    if (permissions.isNotEmpty) return permissions.join(' · ');
    return _isDefaultRole(role) ? l10n.defaultRole : l10n.noRolePermissions;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          Navigator.of(context).maybePop();
        },
      },
      child: Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: Text(l10n.roleManagement),
          backgroundColor: colors.surface,
          scrolledUnderElevation: 0,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.icon(
                  onPressed: widget.isHost ? () => _editRole() : null,
                  icon: const Icon(Icons.add),
                  label: Text(l10n.createNewRole),
                ),
              ),
              const SizedBox(height: 12),
              for (final role in _roles)
                ListTile(
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: Color(role['color'] as int),
                  ),
                  title: Text(role['roleName'] as String),
                  subtitle: Text(_permissionSummary(role)),
                  trailing: IconButton(
                    tooltip: l10n.editRole,
                    onPressed: widget.isHost
                        ? () => _editRole(role: role)
                        : null,
                    icon: const Icon(Icons.edit),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleDraft {
  const _RoleDraft({
    required this.name,
    required this.color,
    required this.canCopyLink,
    required this.canDeleteMembers,
  });

  final String name;
  final Color color;
  final bool canCopyLink;
  final bool canDeleteMembers;
}

class _RoleEditorDialog extends StatefulWidget {
  const _RoleEditorDialog({
    required this.title,
    required this.initialName,
    required this.initialColor,
    required this.canCopyLink,
    required this.canDeleteMembers,
    required this.lockName,
  });

  final String title;
  final String initialName;
  final Color initialColor;
  final bool canCopyLink;
  final bool canDeleteMembers;
  final bool lockName;

  @override
  State<_RoleEditorDialog> createState() => _RoleEditorDialogState();
}

class _RoleEditorDialogState extends State<_RoleEditorDialog> {
  static const _colors = _RoleManagementScreenState._colors;
  late final TextEditingController _nameController = TextEditingController(
    text: widget.initialName,
  );
  late Color _selectedColor = widget.initialColor;
  late bool _canCopyLink = widget.canCopyLink;
  late bool _canDeleteMembers = widget.canDeleteMembers;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameController,
              autofocus: !widget.lockName,
              enabled: !widget.lockName,
              maxLength: 40,
              decoration: InputDecoration(labelText: l10n.roleName),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 16),
            Text(l10n.roleColor),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final color in _colors)
                  InkWell(
                    onTap: () => setState(() => _selectedColor = color),
                    customBorder: const CircleBorder(),
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: color,
                      child: color == _selectedColor
                          ? const Icon(
                              Icons.check,
                              size: 18,
                              color: Colors.black,
                            )
                          : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.accessGroupLink),
              value: _canCopyLink,
              onChanged: (value) =>
                  setState(() => _canCopyLink = value ?? false),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.deleteMembers),
              value: _canDeleteMembers,
              onChanged: (value) =>
                  setState(() => _canDeleteMembers = value ?? false),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            final name = widget.lockName
                ? 'Member'
                : _nameController.text.trim();
            if (name.isEmpty) return;
            Navigator.pop(
              context,
              _RoleDraft(
                name: name,
                color: _selectedColor,
                canCopyLink: _canCopyLink,
                canDeleteMembers: _canDeleteMembers,
              ),
            );
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
