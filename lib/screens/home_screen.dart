import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../l10n/localized_error.dart';
import '../models/turn_config.dart';
import '../widgets/turn_config_dialog.dart';
import 'settings_screen.dart';
import 'room_screen.dart';
import 'chat_room_screen.dart';
import 'group_info_screen.dart';
import '../services/signaling_service.dart';
import '../services/chat_room_link.dart';
import '../services/local_database_service.dart';

class _SavedChatRoom {
  const _SavedChatRoom({
    required this.roomName,
    required this.roomLink,
    required this.isHost,
    this.isKicked = false,
    this.description,
    this.avatar,
    this.lastMessage,
  });

  final String roomName;
  final String roomLink;
  final bool isHost;
  final bool isKicked;
  final String? description;
  final String? avatar;
  final String? lastMessage;

  _SavedChatRoom copyWith({String? lastMessage}) => _SavedChatRoom(
    roomName: roomName,
    roomLink: roomLink,
    isHost: isHost,
    isKicked: isKicked,
    description: description,
    avatar: avatar,
    lastMessage: lastMessage ?? this.lastMessage,
  );

  Map<String, Object> toJson() => {
    'roomName': roomName,
    'roomLink': roomLink,
    'isHost': isHost,
    'isKicked': isKicked,
    'description': ?description,
    'avatar': ?avatar,
    'lastMessage': ?lastMessage,
  };

  factory _SavedChatRoom.fromJson(Map<String, dynamic> json) {
    final roomName = json['roomName'];
    final roomLink = json['roomLink'];
    final isHost = json['isHost'];
    final isKicked = json['isKicked'];
    if (roomName is! String ||
        roomName.trim().isEmpty ||
        roomLink is! String ||
        ChatRoomLink.tryParse(roomLink) == null ||
        isHost is! bool) {
      throw const FormatException('Invalid saved chat room.');
    }
    final description = json['description'];
    final avatar = json['avatar'];
    final lastMessage = json['lastMessage'];
    return _SavedChatRoom(
      roomName: roomName,
      roomLink: roomLink,
      isHost: isHost,
      isKicked: isKicked == true,
      description: description is String && description.trim().isNotEmpty
          ? description.trim()
          : null,
      avatar: avatar is String && avatar.trim().isNotEmpty ? avatar : null,
      lastMessage: lastMessage is String && lastMessage.trim().isNotEmpty
          ? lastMessage
          : null,
    );
  }

  factory _SavedChatRoom.fromDatabaseRow(Map<String, dynamic> row) {
    final roomName = row['roomName'];
    final roomLink = row['roomLink'];
    final isHost = row['isHost'];
    final isKicked = row['isKicked'];
    final description = row['description'];
    final avatar = row['avatar'];
    final lastMessage = row['lastMessage'];
    return _SavedChatRoom(
      roomName: roomName is String && roomName.trim().isNotEmpty
          ? roomName.trim()
          : 'Unknown room',
      roomLink: roomLink is String && roomLink.trim().isNotEmpty
          ? roomLink.trim()
          : '',
      isHost: isHost is bool ? isHost : false,
      isKicked: isKicked == true,
      description: description is String && description.trim().isNotEmpty
          ? description.trim()
          : null,
      avatar: avatar is String && avatar.trim().isNotEmpty ? avatar : null,
      lastMessage: lastMessage is String && lastMessage.trim().isNotEmpty
          ? lastMessage
          : null,
    );
  }
}

class _CloseActiveChatIntent extends Intent {
  const _CloseActiveChatIntent();
}

enum _GroupAvatarSource { gallery, files }

class _VoiceChatModeSwitch extends StatefulWidget {
  const _VoiceChatModeSwitch({
    required this.isChatMode,
    required this.isMobile,
    required this.voiceLabel,
    required this.chatLabel,
    required this.onChanged,
  });

  final bool isChatMode;
  final bool isMobile;
  final String voiceLabel;
  final String chatLabel;
  final Future<bool> Function(bool) onChanged;

  @override
  State<_VoiceChatModeSwitch> createState() => _VoiceChatModeSwitchState();
}

class _VoiceChatModeSwitchState extends State<_VoiceChatModeSwitch> {
  late bool _selectedChat = widget.isChatMode;
  bool _isTransitioning = false;

  @override
  void didUpdateWidget(covariant _VoiceChatModeSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isTransitioning && widget.isChatMode != oldWidget.isChatMode) {
      _selectedChat = widget.isChatMode;
    }
  }

  Future<void> _selectMode(bool chatMode) async {
    if (_isTransitioning || chatMode == _selectedChat) return;
    setState(() {
      _selectedChat = chatMode;
      _isTransitioning = true;
    });
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (!mounted) return;
    final modeChanged = await widget.onChanged(chatMode);
    if (!mounted) return;
    setState(() {
      if (!modeChanged) _selectedChat = widget.isChatMode;
      _isTransitioning = false;
    });
  }

  Widget _buildOption({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected
                    ? colorScheme.onPrimary
                    : colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: selected
                      ? colorScheme.onPrimary
                      : colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: SizedBox(
        height: 48,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 200),
              curve: Curves.fastOutSlowIn,
              alignment: widget.isMobile
                  ? _selectedChat
                        ? Alignment.centerRight
                        : Alignment.centerLeft
                  : _selectedChat
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                _buildOption(
                  icon: Icons.mic_rounded,
                  label: widget.voiceLabel,
                  selected: !_selectedChat,
                  onTap: () => unawaited(_selectMode(false)),
                ),
                _buildOption(
                  icon: Icons.chat_rounded,
                  label: widget.chatLabel,
                  selected: _selectedChat,
                  onTap: () => unawaited(_selectMode(true)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _hostIpController = TextEditingController();
  final _hostIpFocusNode = FocusNode();
  final _portController = TextEditingController(text: '8080');
  final _chatRoomNameController = TextEditingController();
  final _chatRoomLinkController = TextEditingController();
  final _chatDescriptionController = TextEditingController();
  static const _legacySavedIpsPreferenceKey = 'saved_ips';
  static const _maxSavedIps = 5;
  String get _savedIpsPreferenceKey => 'saved_ips_${Platform.operatingSystem}';
  String get _legacySavedIpsCleanupKey =>
      'saved_ips_legacy_cleanup_done_${Platform.operatingSystem}';
  bool _isStartingRoom = false;
  bool _isJoiningChatRoom = false;
  bool _isPickingAvatar = false;
  String? _selectedGroupAvatarPath;
  bool _isChatMode = false;
  bool _isCreatingGroup = true;
  int _chatTabIndex = 0; // 0 = Chats, 1 = Add. Defaults to Chats.
  String? _activeChatRoomLink; // Room shown in the desktop right pane.
  bool _activeChatRoomOffline = false; // Whether that pane is offline.
  bool _isLoadingUsername = true;
  bool _showAllTurnConfigs = false;
  String? _displayName;
  List<String> _savedIps = const [];
  List<_SavedChatRoom> _savedChatRooms = const [];
  final Map<String, bool> _roomOnlineStatus = {};
  Timer? _statusTimer;
  bool _isRefreshingRoomStatuses = false;
  bool _isSyncingSavedRoomHistory = false;
  int _observedMessageRevision = 0;
  List<TurnConfig> _turnConfigs = const [];
  int? _selectedTurnConfigIndex;
  SignalingService? _observedSignaling;
  VoidCallback? _signalingListener;
  int _observedMetadataRevision = 0;

  @override
  void initState() {
    super.initState();
    _statusTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(_refreshRoomOnlineStatus()),
    );
    _loadDisplayName();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final signaling = context.read<SignalingService>();
    if (identical(signaling, _observedSignaling)) return;
    if (_observedSignaling != null && _signalingListener != null) {
      _observedSignaling!.removeListener(_signalingListener!);
    }
    _observedSignaling = signaling;
    _observedMetadataRevision = signaling.chatMetadataRevision;
    _observedMessageRevision = signaling.chatRoomMessageRevision;
    _signalingListener = _handleSignalingChanged;
    signaling.addListener(_signalingListener!);
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    if (_observedSignaling != null && _signalingListener != null) {
      _observedSignaling!.removeListener(_signalingListener!);
    }
    _hostIpController.dispose();
    _hostIpFocusNode.dispose();
    _portController.dispose();
    _chatRoomNameController.dispose();
    _chatRoomLinkController.dispose();
    _chatDescriptionController.dispose();
    super.dispose();
  }

  void _handleSignalingChanged() {
    final signaling = _observedSignaling;
    if (!mounted || signaling == null) return;
    final metadataChanged =
        signaling.chatMetadataRevision != _observedMetadataRevision;
    final messagesChanged =
        signaling.chatRoomMessageRevision != _observedMessageRevision;
    if (!metadataChanged && !messagesChanged) return;
    _observedMetadataRevision = signaling.chatMetadataRevision;
    _observedMessageRevision = signaling.chatRoomMessageRevision;
    unawaited(_loadChatRooms());
  }

  Future<void> _loadDisplayName() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await _loadSavedIps(preferences);
      await _loadChatRooms();
      await _loadTurnConfigs(preferences);
      final savedName = preferences.getString('display_name')?.trim();
      if (savedName != null && savedName.isNotEmpty) {
        if (mounted) {
          setState(() {
            _displayName = savedName;
            _isLoadingUsername = false;
          });
        }
        return;
      }

      if (!mounted) return;
      final displayName = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _UsernameDialog(preferences: preferences),
      );
      if (mounted && displayName != null) {
        setState(() {
          _displayName = displayName;
          _isLoadingUsername = false;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoadingUsername = false);
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.couldNotLoadName('$error'))));
    }
  }

  Future<void> _loadSavedIps(SharedPreferences preferences) async {
    try {
      if (!(preferences.getBool(_legacySavedIpsCleanupKey) ?? false)) {
        await preferences.remove(_legacySavedIpsPreferenceKey);
        final cleanupRecorded = await preferences.setBool(
          _legacySavedIpsCleanupKey,
          true,
        );
        if (!cleanupRecorded) {
          throw StateError('Legacy saved IP cleanup could not be recorded.');
        }
      }
      final savedIps = preferences.getStringList(_savedIpsPreferenceKey) ?? [];
      final validIps = savedIps
          .map((ip) => ip.trim())
          .where(_isValidIpv4)
          .toSet()
          .take(_maxSavedIps)
          .toList();
      if (!mounted) return;
      setState(() => _savedIps = validIps);
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _rememberIp(String address) async {
    final normalizedAddress = address.trim();
    if (!_isValidIpv4(normalizedAddress)) return;

    try {
      final preferences = await SharedPreferences.getInstance();
      final updatedIps = <String>[
        normalizedAddress,
        ..._savedIps.where((ip) => ip != normalizedAddress),
      ].take(_maxSavedIps).toList();
      final saved = await preferences.setStringList(
        _savedIpsPreferenceKey,
        updatedIps,
      );
      if (!saved) throw StateError('The IP address could not be saved.');
      if (mounted) setState(() => _savedIps = updatedIps);
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _loadChatRooms() async {
    try {
      final database = context.read<LocalDatabaseService>();
      final signaling = context.read<SignalingService>();
      // One-time migration from the legacy SharedPreferences list.
      final preferences = await SharedPreferences.getInstance();
      final legacyEntries = preferences.getStringList('saved_chat_rooms') ?? [];
      if (legacyEntries.isNotEmpty && database.getAllRooms().isEmpty) {
        for (final encoded in legacyEntries) {
          final decoded = jsonDecode(encoded);
          if (decoded is! Map<String, dynamic>) continue;
          try {
            final room = _SavedChatRoom.fromJson(decoded);
            final code = ChatRoomLink.tryParse(room.roomLink)?.code;
            await database.upsertRoom(
              roomId: code ?? room.roomLink,
              roomName: room.roomName,
              roomCode: code ?? room.roomLink,
              roomLink: room.roomLink,
              isHost: room.isHost,
              description: room.description,
              avatar: room.avatar,
            );
          } on FormatException {
            continue;
          }
        }
      }
      final rooms = database
          .getAllRooms()
          .map(_SavedChatRoom.fromDatabaseRow)
          .toList();
      final roomsWithPreviews = await Future.wait(
        rooms.map((room) async {
          final currentPreview = signaling.lastChatRoomMessageFor(
            room.roomName,
          );
          if (currentPreview != null) {
            return room.copyWith(lastMessage: currentPreview.text);
          }
          if (room.lastMessage != null) return room;
          final latestMessage = await signaling.loadLastChatRoomMessage(
            room.roomName,
          );
          return room.copyWith(lastMessage: latestMessage?.text);
        }),
      );
      if (mounted) {
        setState(() => _savedChatRooms = roomsWithPreviews);
        unawaited(_refreshRoomOnlineStatus());
      }
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _refreshRoomOnlineStatus() async {
    if (_isRefreshingRoomStatuses || !mounted) return;
    _isRefreshingRoomStatuses = true;
    try {
      final signaling = _observedSignaling;
      final database = context.read<LocalDatabaseService>();
      final updatedStatuses = <String, bool>{};
      await Future.wait(
        List<_SavedChatRoom>.of(_savedChatRooms).map((room) async {
          final parsed = ChatRoomLink.tryParse(room.roomLink);
          if (room.isKicked ||
              (parsed != null &&
                  (database.isRoomKicked(parsed.code) ||
                      signaling?.isChatRoomKickedFor(parsed.code) == true))) {
            updatedStatuses[room.roomLink] = false;
            return;
          }
          var isReachable =
              parsed != null &&
              await LocalDatabaseService.isHostReachable(
                parsed.ip,
                parsed.port,
              );
          if (room.isHost) {
            isReachable =
                isReachable &&
                signaling != null &&
                signaling.isChatRoomHost &&
                signaling.chatRoomName == room.roomName;
          }
          if (parsed != null &&
              (database.isRoomKicked(parsed.code) ||
                  signaling?.isChatRoomKickedFor(parsed.code) == true)) {
            isReachable = false;
          }
          updatedStatuses[room.roomLink] = isReachable;
        }),
      );
      if (!mounted) return;
      setState(() {
        _roomOnlineStatus
          ..clear()
          ..addAll(updatedStatuses);
      });
    } finally {
      _isRefreshingRoomStatuses = false;
    }
    unawaited(_syncSavedRoomHistory());
  }

  Future<void> _syncSavedRoomHistory() async {
    if (_isSyncingSavedRoomHistory || !mounted) return;
    final displayName = _displayName?.trim() ?? '';
    if (displayName.isEmpty) return;
    final signaling = _observedSignaling;
    if (signaling == null) return;
    _isSyncingSavedRoomHistory = true;
    try {
      final rooms = List<_SavedChatRoom>.of(_savedChatRooms);
      await Future.wait(
        rooms.where((room) => !room.isHost && !room.isKicked).map((room) async {
          if (!(_roomOnlineStatus[room.roomLink] ?? false)) return;
          final parsed = ChatRoomLink.tryParse(room.roomLink);
          if (parsed == null) return;
          await signaling.syncSavedChatRoomHistory(
            hostIp: parsed.ip,
            port: parsed.port,
            roomCode: parsed.code,
            roomName: room.roomName,
            displayName: displayName,
          );
        }),
      );
    } finally {
      _isSyncingSavedRoomHistory = false;
    }
  }

  Future<void> _rememberChatRoom(_SavedChatRoom room) async {
    try {
      final database = context.read<LocalDatabaseService>();
      final code = ChatRoomLink.tryParse(room.roomLink)?.code;
      await database.upsertRoom(
        roomId: code ?? room.roomLink,
        roomName: room.roomName,
        roomCode: code ?? room.roomLink,
        roomLink: room.roomLink,
        isHost: room.isHost,
        description: room.description,
        avatar: room.avatar,
        lastMessage:
            context
                .read<SignalingService>()
                .lastChatRoomMessageFor(room.roomName)
                ?.text ??
            room.lastMessage,
      );
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _hostChatRoom({
    String? roomName,
    String? roomCode,
    String? description,
    String? avatar,
  }) async {
    final name = (roomName ?? _chatRoomNameController.text).trim();
    final displayName = _displayName?.trim() ?? '';
    if (name.isEmpty || displayName.isEmpty) {
      if (mounted && name.isEmpty) {
        _showError(const SignalingException('Enter a room name.'));
      } else if (mounted && displayName.isEmpty) {
        _showError(const SignalingException('Enter your display name.'));
      }
      return;
    }
    if (_isStartingRoom) return;
    setState(() => _isStartingRoom = true);
    final signaling = context.read<SignalingService>();
    try {
      final initialRoomLink = await signaling.hostChatRoom(
        roomName: name,
        displayName: displayName,
        roomCode: roomCode,
      );
      await signaling.updateChatRoomMetadata(
        name: name,
        description: description,
        avatar: avatar,
      );
      final roomLink = signaling.chatRoomLink ?? initialRoomLink;
      await _rememberChatRoom(
        _SavedChatRoom(
          roomName: name,
          roomLink: roomLink,
          isHost: true,
          description: description,
          avatar: avatar,
        ),
      );
      await _loadChatRooms();
      if (!mounted) return;
      setState(() {
        _chatRoomNameController.clear();
        _chatRoomLinkController.clear();
        _chatDescriptionController.clear();
        _selectedGroupAvatarPath = null;
      });
      _openChatRoomScreen(
        roomName: name,
        roomLink: roomLink,
        isHost: true,
        avatar: avatar,
      );
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _isStartingRoom = false);
    }
  }

  Future<void> _selectGroupAvatar() async {
    if (_isPickingAvatar) return;
    final isPersian = Localizations.localeOf(context).languageCode == 'fa';
    setState(() => _isPickingAvatar = true);
    try {
      final source = Platform.isWindows
          ? _GroupAvatarSource.files
          : await showModalBottomSheet<_GroupAvatarSource>(
              context: context,
              showDragHandle: true,
              builder: (sheetContext) => SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.photo_library_outlined),
                        title: Text(AppLocalizations.of(context)!.gallery),
                        onTap: () =>
                            Navigator.of(sheetContext)
                                .pop(_GroupAvatarSource.gallery),
                      ),
                      ListTile(
                        leading: const Icon(Icons.folder_open_rounded),
                        title: Text(AppLocalizations.of(context)!.files),
                        onTap: () =>
                            Navigator.of(sheetContext)
                                .pop(_GroupAvatarSource.files),
                      ),
                    ],
                  ),
                ),
              ),
            );
      if (source == null || !mounted) return;
      if (!await _requestAvatarPermission()) return;

      final String? sourcePath;
      if (source == _GroupAvatarSource.gallery && !Platform.isWindows) {
        final pickedImage = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 85,
        );
        sourcePath = pickedImage?.path;
      } else {
        final file = await FilePicker.pickFile(
          type: Platform.isAndroid ? FileType.custom : FileType.image,
          allowedExtensions: Platform.isAndroid
              ? const [
                  'jpg',
                  'jpeg',
                  'png',
                  'webp',
                  'bmp',
                  'gif',
                  'heic',
                  'heif',
                ]
              : null,
        );
        sourcePath = file?.path;
      }
      if (sourcePath == null || !mounted) return;
      final sourceFile = File(sourcePath);
      if (!await sourceFile.exists()) {
        throw FileSystemException('The selected image could not be opened.');
      }
      if (await sourceFile.length() > 20 * 1024 * 1024) {
        throw StateError('Choose an image smaller than 20 MB.');
      }
      if (!mounted) return;

      if (Platform.isAndroid || Platform.isIOS) {
        final croppedImage = await ImageCropper().cropImage(
          sourcePath: sourcePath,
          aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
          maxWidth: 256,
          maxHeight: 256,
          compressFormat: ImageCompressFormat.jpg,
          compressQuality: 80,
          uiSettings: [
            if (Platform.isAndroid)
              AndroidUiSettings(
                toolbarTitle: isPersian
                    ? 'برش تصویر گروه'
                    : 'Crop group picture',
                lockAspectRatio: true,
                cropStyle: CropStyle.circle,
                showCropGrid: true,
              ),
            if (Platform.isIOS)
              IOSUiSettings(
                title: isPersian ? 'برش تصویر گروه' : 'Crop group picture',
                aspectRatioLockEnabled: true,
                cropStyle: CropStyle.circle,
              ),
          ],
        );
        if (croppedImage == null) return;
        final avatarPath = await _persistGroupAvatarFile(
          croppedImage.path,
          '.jpg',
        );
        if (!mounted) return;
        setState(() => _selectedGroupAvatarPath = avatarPath);
      } else {
        final croppedBytes = await showDialog<Uint8List>(
          context: context,
          builder: (_) => _DesktopAvatarCropDialog(imagePath: sourcePath!),
        );
        if (croppedBytes == null) return;
        final avatarPath = await _persistGroupAvatar(croppedBytes, '.png');
        if (!mounted) return;
        setState(() => _selectedGroupAvatarPath = avatarPath);
      }
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _isPickingAvatar = false);
    }
  }

  Future<bool> _requestAvatarPermission() async {
    if (!Platform.isAndroid && !Platform.isIOS) return true;
    var status = await Permission.photos.request();
    if (status.isGranted || status.isLimited) return true;
    if (Platform.isAndroid) {
      status = await Permission.storage.request();
      if (status.isGranted || status.isLimited) return true;
    }
    if (mounted) {
      _showError(
        SignalingException(AppLocalizations.of(context)!.photoPermissionDenied),
      );
    }
    return false;
  }

  Future<String> _persistGroupAvatar(List<int> bytes, String extension) async {
    final storageDirectory = await context
        .read<SignalingService>()
        .getUserStorageDirectory();
    final avatarDirectory = Directory(
      '${storageDirectory.path}${Platform.pathSeparator}group_avatars',
    );
    await avatarDirectory.create(recursive: true);
    final path =
        '${avatarDirectory.path}${Platform.pathSeparator}'
        'avatar_${DateTime.now().microsecondsSinceEpoch}$extension';
    await File(path).writeAsBytes(bytes, flush: true);
    return path;
  }

  Future<String> _persistGroupAvatarFile(
    String sourcePath,
    String extension,
  ) async {
    final storageDirectory = await context
        .read<SignalingService>()
        .getUserStorageDirectory();
    final avatarDirectory = Directory(
      '${storageDirectory.path}${Platform.pathSeparator}group_avatars',
    );
    await avatarDirectory.create(recursive: true);
    final path =
        '${avatarDirectory.path}${Platform.pathSeparator}'
        'avatar_${DateTime.now().microsecondsSinceEpoch}$extension';
    await File(sourcePath).copy(path);
    return path;
  }

  Future<void> _joinChatRoom({
    String? roomLink,
    _SavedChatRoom? savedRoom,
    bool openOfflineOnFailure = false,
  }) async {
    final displayName = _displayName?.trim() ?? '';
    final rawLink = (roomLink ?? _chatRoomLinkController.text).trim();
    final parsed = ChatRoomLink.tryParse(rawLink);
    if (parsed == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.invalidRoomLink),
          ),
        );
      }
      return;
    }
    final database = context.read<LocalDatabaseService>();
    final signaling = context.read<SignalingService>();
    if (savedRoom?.isKicked == true ||
        database.isRoomKicked(parsed.code) ||
        signaling.isChatRoomKickedFor(parsed.code)) {
      _openChatRoomScreen(
        roomName: savedRoom?.roomName ?? parsed.code,
        roomLink: rawLink,
        isHost: savedRoom?.isHost ?? false,
        description: savedRoom?.description,
        avatar: savedRoom?.avatar,
        isOffline: true,
      );
      return;
    }
    final knownRoomName = savedRoom?.roomName.trim() ?? '';
    if (displayName.isEmpty) {
      if (mounted) {
        _showError(const SignalingException('Enter your display name.'));
      }
      return;
    }
    if (_isStartingRoom) return;
    setState(() {
      _isStartingRoom = true;
      _isJoiningChatRoom = true;
    });
    var connectionEstablished = false;
    try {
      await signaling.joinChatRoom(
        hostIp: parsed.ip,
        port: parsed.port,
        roomCode: parsed.code,
        roomName: knownRoomName,
        displayName: displayName,
      );
      connectionEstablished = true;
      final name = signaling.chatRoomName?.trim() ?? '';
      if (name.isEmpty) {
        throw StateError('The host did not send the room name.');
      }
      final roomLink = signaling.chatRoomLink ?? parsed.build();
      await _rememberChatRoom(
        _SavedChatRoom(
          roomName: name,
          roomLink: roomLink,
          isHost: false,
          description: signaling.chatRoomDescription,
          avatar: signaling.chatRoomAvatarUrl,
        ),
      );
      await _loadChatRooms();
      if (!mounted) return;
      setState(() {
        _chatRoomNameController.clear();
        _chatRoomLinkController.clear();
        _chatDescriptionController.clear();
        _selectedGroupAvatarPath = null;
      });
      _openChatRoomScreen(
        roomName: name,
        roomLink: roomLink,
        isHost: false,
        avatar: signaling.chatRoomAvatarUrl,
      );
    } catch (error) {
      final wasKicked = signaling.isChatRoomKickedFor(parsed.code);
      if (!connectionEstablished &&
          mounted &&
          (wasKicked || (openOfflineOnFailure && savedRoom != null))) {
        _openChatRoomScreen(
          roomName: savedRoom?.roomName ?? parsed.code,
          roomLink: savedRoom?.roomLink ?? rawLink,
          isHost: savedRoom?.isHost ?? false,
          description: savedRoom?.description,
          avatar: savedRoom?.avatar,
          isOffline: true,
        );
      } else if (mounted) {
        _showError(error);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isStartingRoom = false;
          _isJoiningChatRoom = false;
        });
      }
    }
  }

  Future<bool?> _resolveHostedRoomExit(SignalingService signaling) async {
    var keepHosting = signaling.keepHostingPreference;
    if (keepHosting == null) {
      final choice = await ChatRoomScreen.showHostExitDialog(context);
      if (!mounted || choice == null) return null;
      keepHosting = choice.keepHosting;
      if (choice.remember) {
        signaling.keepHostingPreference = keepHosting;
      }
    }
    if (!keepHosting) {
      try {
        await signaling.leaveChatRoom();
      } catch (error) {
        if (mounted) _showError(error);
        return null;
      }
    }
    return keepHosting;
  }

  Future<void> _closeActiveChatPane() async {
    final roomLink = _activeChatRoomLink;
    if (roomLink == null) return;
    final signaling = context.read<SignalingService>();
    final roomCode = ChatRoomLink.tryParse(roomLink)?.code;
    if (roomCode != null &&
        signaling.isChatRoomHost &&
        signaling.chatRoomCode == roomCode) {
      final keepHosting = await _resolveHostedRoomExit(signaling);
      if (!mounted || keepHosting == null) return;
    }
    if (!mounted) return;
    setState(() {
      _activeChatRoomLink = null;
      _activeChatRoomOffline = false;
    });
  }

  Future<bool> _selectMode(bool chatMode) async {
    if (chatMode == _isChatMode) return true;
    final signaling = context.read<SignalingService>();
    final activeRoomCode = ChatRoomLink.tryParse(_activeChatRoomLink ?? '')
        ?.code;
    final isLeavingHostedRoom =
        _isChatMode &&
        !chatMode &&
        activeRoomCode != null &&
        signaling.isChatRoomHost &&
        signaling.chatRoomCode == activeRoomCode;
    if (isLeavingHostedRoom) {
      final keepHosting = await _resolveHostedRoomExit(signaling);
      if (!mounted || keepHosting == null) return false;
      if (!keepHosting) {
        setState(() {
          _activeChatRoomLink = null;
          _activeChatRoomOffline = false;
          _isChatMode = chatMode;
        });
        return true;
      }
    }
    if (!mounted) return false;
    setState(() {
      _isChatMode = chatMode;
      if (chatMode) _chatTabIndex = 0;
    });
    return true;
  }

  bool get _isWideLayout {
    if (!mounted) return false;
    return MediaQuery.sizeOf(context).width > 800;
  }

  /// Opens a chat room: split view on desktop, full route on mobile.
  void _openChatRoomScreen({
    required String roomName,
    required String roomLink,
    required bool isHost,
    String? description,
    String? avatar,
    bool isOffline = false,
  }) {
    if (_isWideLayout) {
      setState(() {
        _activeChatRoomLink = roomLink;
        _activeChatRoomOffline = isOffline;
        _chatTabIndex = 0;
      });
      return;
    }
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (context, animation, secondaryAnimation) => ChatRoomScreen(
          roomName: roomName,
          username: _displayName ?? '',
          roomLink: roomLink,
          isHost: isHost,
          roomDescription: description,
          isOffline: isOffline,
          roomAvatar: avatar,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final slideAnimation =
              Tween<Offset>(
                begin: const Offset(0.08, 0),
                end: Offset.zero,
              ).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              );
          return SlideTransition(position: slideAnimation, child: child);
        },
      ),
    );
  }

  Future<void> _openSavedChatRoom(_SavedChatRoom room) async {
    if (_isStartingRoom) return;
    final signaling = context.read<SignalingService>();
    final parsed = ChatRoomLink.tryParse(room.roomLink);
    void openReadOnly() {
      if (!mounted) return;
      _openChatRoomScreen(
        roomName: room.roomName,
        roomLink: room.roomLink,
        isHost: room.isHost,
        description: room.description,
        avatar: room.avatar,
        isOffline: true,
      );
    }

    if (room.isHost) {
      final isCurrentlyHostingThisRoom =
          parsed != null &&
          signaling.isChatRoomHost &&
          signaling.chatRoomCode == parsed.code;
      if (isCurrentlyHostingThisRoom) {
        _openChatRoomScreen(
          roomName: signaling.chatRoomName!,
          roomLink: signaling.chatRoomLink!,
          isHost: true,
          description: room.description,
          avatar: signaling.chatRoomAvatarUrl ?? room.avatar,
        );
        return;
      }

      final l10n = AppLocalizations.of(context)!;
      final choice = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.rehostDialogTitle),
          content: Text(l10n.rehostDialogMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('cancel'),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('history'),
              child: Text(l10n.viewHistory),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('rehost'),
              child: Text(l10n.rehostRoom),
            ),
          ],
        ),
      );
      if (!mounted || choice == null || choice == 'cancel') return;
      if (choice == 'history') {
        openReadOnly();
        return;
      }
      await _hostChatRoom(
        roomName: room.roomName,
        roomCode: parsed?.code,
        description: room.description,
        avatar: room.avatar,
      );
      return;
    }

    final reachable =
        parsed != null &&
        parsed.ip.isNotEmpty &&
        await LocalDatabaseService.isHostReachable(parsed.ip, parsed.port);
    if (!mounted) return;
    if (!reachable) {
      openReadOnly();
      return;
    }

    final endpointIsHostingAnotherRoom =
        signaling.isChatRoomHost &&
        signaling.chatRoomIp == parsed.ip &&
        signaling.chatRoomPort == parsed.port &&
        signaling.chatRoomCode != parsed.code;
    if (endpointIsHostingAnotherRoom) {
      openReadOnly();
      return;
    }

    await _joinChatRoom(
      roomLink: room.roomLink,
      savedRoom: room,
      openOfflineOnFailure: true,
    );
  }

  Future<void> _openSavedGroupInfo(_SavedChatRoom room) async {
    final signaling = context.read<SignalingService>();
    final l10n = AppLocalizations.of(context)!;
    final roomCode = ChatRoomLink.tryParse(room.roomLink)?.code;
    final isConnectedRoom =
        roomCode != null &&
        signaling.chatRoomCode == roomCode &&
        signaling.isHostOnline;
    await GroupInfoScreen.open(
      context: context,
      groupName: room.roomName,
      description: room.description,
      avatar: isConnectedRoom
          ? signaling.chatRoomAvatarUrl ?? room.avatar
          : room.avatar,
      roomCode: roomCode,
      roomLink: room.roomLink,
      isHost: room.isHost,
      members: isConnectedRoom && signaling.chatRoomMembers.isNotEmpty
          ? signaling.chatRoomMembers
          : [
              ChatRoomMember(
                name: _displayName ?? l10n.unknownMember,
                isHost: room.isHost,
              ),
            ],
    );
    if (room.isHost && mounted) await _loadChatRooms();
  }

  bool _canCopySavedRoomLink(_SavedChatRoom room) {
    if (room.isKicked) return false;
    if (room.isHost) return true;
    final roomCode = ChatRoomLink.tryParse(room.roomLink)?.code;
    return roomCode != null &&
        context.read<SignalingService>().canCopyChatRoomLink(roomCode);
  }

  Future<void> _showDesktopRoomMenu(
    _SavedChatRoom room,
    TapUpDetails details,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final canCopyLink = _canCopySavedRoomLink(room);
    final screenSize = MediaQuery.sizeOf(context);
    final position = RelativeRect.fromLTRB(
      details.globalPosition.dx,
      details.globalPosition.dy,
      screenSize.width - details.globalPosition.dx,
      screenSize.height - details.globalPosition.dy,
    );
    final action = await showMenu<String>(
      context: context,
      position: position,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      items: [
        PopupMenuItem(
          value: 'groupInfo',
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Text(l10n.groupInfo),
        ),
        if (canCopyLink)
          PopupMenuItem(
            value: 'copyLan',
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Text(l10n.copyLanLink),
          ),
        if (canCopyLink)
          PopupMenuItem(
            value: 'copyPublic',
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Text(l10n.copyPublicLink),
          ),
        PopupMenuItem(
          value: 'delete',
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Text(l10n.delete),
        ),
      ],
    );
    await _handleSavedRoomMenuAction(room, action);
  }

  Future<void> _showMobileRoomMenu(_SavedChatRoom room) async {
    final l10n = AppLocalizations.of(context)!;
    final canCopyLink = _canCopySavedRoomLink(room);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: Text(l10n.groupInfo),
                onTap: () => Navigator.of(sheetContext).pop('groupInfo'),
              ),
              if (canCopyLink)
                ListTile(
                  leading: const Icon(Icons.link_rounded),
                  title: Text(l10n.copyLanLink),
                  onTap: () => Navigator.of(sheetContext).pop('copyLan'),
                ),
              if (canCopyLink)
                ListTile(
                  leading: const Icon(Icons.public_rounded),
                  title: Text(l10n.copyPublicLink),
                  onTap: () => Navigator.of(sheetContext).pop('copyPublic'),
                ),
              ListTile(
                minTileHeight: 72,
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  l10n.delete,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () => Navigator.of(sheetContext).pop('delete'),
              ),
            ],
          ),
        ),
      ),
    );
    await _handleSavedRoomMenuAction(room, action);
  }

  Future<void> _handleSavedRoomMenuAction(
    _SavedChatRoom room,
    String? action,
  ) async {
    switch (action) {
      case 'groupInfo':
        await _openSavedGroupInfo(room);
        return;
      case 'delete':
        await _deleteSavedRoom(room);
        return;
      case 'copyLan':
        await _copySavedLanLink(room);
        return;
      case 'copyPublic':
        await _copySavedPublicLink(room);
        return;
    }
  }

  Future<void> _copySavedLanLink(_SavedChatRoom room) async {
    if (!_canCopySavedRoomLink(room)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.noGroupAccess)),
        );
      }
      return;
    }
    await Clipboard.setData(ClipboardData(text: room.roomLink));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.roomLinkCopied)),
    );
  }

  Future<void> _copySavedPublicLink(_SavedChatRoom room) async {
    final l10n = AppLocalizations.of(context)!;
    if (!_canCopySavedRoomLink(room)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.noGroupAccess)));
      return;
    }
    final parsed = ChatRoomLink.tryParse(room.roomLink);
    if (parsed == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.invalidRoomLink)));
      return;
    }

    final signaling = context.read<SignalingService>();
    final isCurrentHost =
        signaling.isChatRoomHost && signaling.chatRoomCode == parsed.code;
    var publicIp = isCurrentHost ? signaling.chatRoomPublicIp : null;
    if (publicIp == null || publicIp.trim().isEmpty) {
      final controller = TextEditingController();
      try {
        publicIp = await showDialog<String>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(l10n.publicIpDialogTitle),
            content: TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: l10n.publicIpField,
                hintText: l10n.publicIpHint,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.of(dialogContext).pop(controller.text.trim()),
                child: Text(l10n.copy),
              ),
            ],
          ),
        );
      } finally {
        controller.dispose();
      }
    }
    if (!mounted || publicIp == null) return;
    final normalizedIp = publicIp.trim();
    if (!_isValidIpv4(normalizedIp)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.enterValidIpv4)));
      return;
    }
    if (isCurrentHost) signaling.setChatRoomPublicIp(normalizedIp);
    final link = ChatRoomLink(
      ip: normalizedIp,
      port: parsed.port,
      code: parsed.code,
    ).build();
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.publicLinkCopied)));
  }

  Future<void> _deleteSavedRoom(_SavedChatRoom room) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.deleteChatTitle),
        content: Text(l10n.deleteChatConfirmation),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.deleteChatCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.deleteChatAction),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    try {
      final code = ChatRoomLink.tryParse(room.roomLink)?.code;
      await context.read<LocalDatabaseService>().deleteRoom(
        code ?? room.roomLink,
      );
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove('chat_history_${room.roomName}');
      await _loadChatRooms();
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _loadTurnConfigs(SharedPreferences preferences) async {
    final encodedConfigs = preferences.getString('turn_configs');
    var configs = <TurnConfig>[];
    if (encodedConfigs != null) {
      try {
        final decoded = jsonDecode(encodedConfigs);
        if (decoded is! List ||
            decoded.any((item) => item is! Map<String, dynamic>)) {
          throw const FormatException('Expected a JSON array of TURN configs.');
        }
        configs = decoded
            .cast<Map<String, dynamic>>()
            .map(TurnConfig.fromJson)
            .toList();
      } catch (error) {
        if (mounted) {
          final l10n = AppLocalizations.of(context)!;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.couldNotLoadTurnConfigs('$error'))),
          );
        }
      }
    }

    final savedIndex = preferences.getInt('selected_turn_config_index');
    if (!mounted) return;
    setState(() {
      _turnConfigs = configs;
      _selectedTurnConfigIndex =
          savedIndex != null && savedIndex >= 0 && savedIndex < configs.length
          ? savedIndex
          : null;
    });
  }

  Future<void> _editDisplayName() async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted) return;
      final name = await showDialog<String>(
        context: context,
        builder: (_) => _UsernameDialog(
          preferences: preferences,
          initialName: _displayName,
        ),
      );
      if (!mounted || name == null) return;
      setState(() {
        _displayName = name;
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.couldNotSaveName('$error'))),
        );
      }
    }
  }

  Future<void> _addTurnConfig() async {
    final config = await showDialog<TurnConfig>(
      context: context,
      builder: (_) => const TurnConfigDialog(),
    );
    if (!mounted || config == null) return;

    await _saveTurnConfigs([
      ..._turnConfigs,
      config,
    ], _selectedTurnConfigIndex ?? _turnConfigs.length);
  }

  Future<void> _editTurnConfig(int index) async {
    final config = await showDialog<TurnConfig>(
      context: context,
      builder: (_) => TurnConfigDialog(initialConfig: _turnConfigs[index]),
    );
    if (!mounted || config == null) return;

    final configs = [..._turnConfigs];
    configs[index] = config;
    await _saveTurnConfigs(configs, _selectedTurnConfigIndex);
  }

  Future<void> _deleteSelectedTurnConfig() async {
    final l10n = AppLocalizations.of(context)!;
    final selectedIndex = _selectedTurnConfigIndex;
    if (selectedIndex == null || selectedIndex >= _turnConfigs.length) return;
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteTurnConfigTitle),
        content: Text(
          l10n.deleteTurnConfigConfirm(_turnConfigs[selectedIndex].name),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (!mounted || shouldDelete != true) return;

    final configs = [..._turnConfigs]..removeAt(selectedIndex);
    final updatedSelectedIndex = configs.isEmpty
        ? null
        : selectedIndex < configs.length
        ? selectedIndex
        : configs.length - 1;
    await _saveTurnConfigs(configs, updatedSelectedIndex);
  }

  Future<void> _saveTurnConfigs(
    List<TurnConfig> configs,
    int? selectedIndex,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setString(
        'turn_configs',
        jsonEncode(configs.map((item) => item.toJson()).toList()),
      );
      if (!saved) {
        throw StateError('The TURN configuration could not be saved.');
      }
      final selectionSaved = selectedIndex == null
          ? await preferences.remove('selected_turn_config_index')
          : await preferences.setInt(
              'selected_turn_config_index',
              selectedIndex,
            );
      if (!selectionSaved) {
        throw StateError('The selected configuration could not be saved.');
      }
      if (mounted) {
        setState(() {
          _turnConfigs = configs;
          _selectedTurnConfigIndex = selectedIndex;
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.couldNotSaveTurnConfig('$error'))),
        );
      }
    }
  }

  Future<void> _selectTurnConfig(int index) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setInt(
        'selected_turn_config_index',
        index,
      );
      if (!saved) {
        throw StateError('The selected configuration could not be saved.');
      }
      if (mounted) setState(() => _selectedTurnConfigIndex = index);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.couldNotSelectTurnConfig('$error'))),
        );
      }
    }
  }

  int? _readPort() {
    final l10n = AppLocalizations.of(context)!;
    final port = int.tryParse(_portController.text.trim());
    if (port == null || port < 1 || port > 65535) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.enterValidPort)));
      return null;
    }
    return port;
  }

  bool _isValidIpv4(String address) {
    final parts = address.split('.');
    return parts.length == 4 &&
        parts.every((part) {
          if (part.isEmpty || part.length > 3) return false;
          final octet = int.tryParse(part);
          return octet != null &&
              part == octet.toString() &&
              octet >= 0 &&
              octet <= 255;
        });
  }

  TurnConfig? get _selectedTurnConfig {
    final index = _selectedTurnConfigIndex;
    if (index == null || index < 0 || index >= _turnConfigs.length) {
      return null;
    }
    return _turnConfigs[index];
  }

  Future<void> _hostRoom() async {
    if (_isStartingRoom || _displayName == null) return;
    final port = _readPort();
    if (port == null) return;
    setState(() => _isStartingRoom = true);
    try {
      await context.read<SignalingService>().startHosting(
        port,
        displayName: _displayName!,
        turnServer: _selectedTurnConfig,
      );
    } catch (error) {
      if (!mounted) return;
      _showError(error);
      return;
    } finally {
      if (mounted) setState(() => _isStartingRoom = false);
    }
    if (!mounted) return;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RoomScreen(isHost: true, port: port),
      ),
    );
  }

  Future<void> _joinRoom() async {
    final l10n = AppLocalizations.of(context)!;
    if (_isStartingRoom || _displayName == null) return;
    final hostIp = _hostIpController.text.trim();
    if (!_isValidIpv4(hostIp)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.enterValidIpv4)));
      return;
    }

    final port = _readPort();
    if (port == null) return;
    setState(() => _isStartingRoom = true);
    final signaling = context.read<SignalingService>();
    try {
      await signaling.joinRoom(
        hostIp: hostIp,
        port: port,
        displayName: _displayName!,
        turnServer: _selectedTurnConfig,
      );
    } catch (error) {
      if (!mounted) return;
      _showError(error);
      return;
    } finally {
      if (mounted) setState(() => _isStartingRoom = false);
    }
    if (!mounted) return;

    FocusManager.instance.primaryFocus?.unfocus();
    final approved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _JoinApprovalDialog(signaling: signaling),
    );
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (approved != true) {
      final wasRejected = signaling.joinRejected;
      final microphoneUnavailable =
          signaling.errorMessage?.contains(
            'Microphone not found or access denied',
          ) ??
          false;
      try {
        await signaling.leaveRoom();
      } catch (error) {
        if (mounted) _showError(error);
      }
      if (mounted && wasRejected) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.joinRejected),
            duration: Duration(seconds: 3),
          ),
        );
      } else if (mounted && microphoneUnavailable) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.microphoneUnavailable)));
      }
      return;
    }

    await _rememberIp(hostIp);
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RoomScreen(isHost: false, hostIp: hostIp, port: port),
      ),
    );
  }

  void _showError(Object error) {
    final message = localizedError(AppLocalizations.of(context)!, error);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Telegram-style toggle: same rounded-rect look as the voice switch.
  Widget _buildModeSwitch() {
    final l10n = AppLocalizations.of(context)!;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: _VoiceChatModeSwitch(
        isChatMode: _isChatMode,
        isMobile: MediaQuery.sizeOf(context).width <= 800,
        voiceLabel: l10n.voice,
        chatLabel: l10n.chat,
        onChanged: _selectMode,
      ),
    );
  }

  Widget _buildEmptyChatPlaceholder() {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.chat_bubble_outline,
            size: 64,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text(
            l10n.selectChatPlaceholder,
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveChatPane() {
    if (_activeChatRoomLink == null) return _buildEmptyChatPlaceholder();
    final room = _savedChatRooms
        .where((saved) => saved.roomLink == _activeChatRoomLink)
        .firstOrNull;
    if (room == null) return _buildEmptyChatPlaceholder();
    return ChatRoomScreen(
      key: ValueKey(room.roomLink),
      roomName: room.roomName,
      username: _displayName ?? '',
      roomLink: room.roomLink,
      isHost: room.isHost,
      roomDescription: room.description,
      isOffline: _activeChatRoomOffline,
      roomAvatar: room.avatar,
      leaveOnDispose: false,
      onClose: () {
        if (!mounted || _activeChatRoomLink != room.roomLink) return;
        setState(() {
          _activeChatRoomLink = null;
          _activeChatRoomOffline = false;
        });
      },
    );
  }

  Widget _buildChatsTab({Key? key}) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final signaling = context.watch<SignalingService>();
    final localDatabase = context.read<LocalDatabaseService>();
    if (_savedChatRooms.isEmpty) {
      return Center(
        key: key,
        child: Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              l10n.noChatRoomHistory,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ),
        ),
      );
    }
    return Align(
      key: key,
      alignment: Alignment.topCenter,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 16, bottom: 16),
        itemCount: _savedChatRooms.length,
        itemBuilder: (context, index) {
          final room = _savedChatRooms[index];
          final isDesktop = MediaQuery.sizeOf(context).width > 800;
          final roomCode = ChatRoomLink.tryParse(room.roomLink)?.code;
          final isOnline =
              !room.isKicked &&
              (roomCode == null ||
                  (!localDatabase.isRoomKicked(roomCode) &&
                      !signaling.isChatRoomKickedFor(roomCode))) &&
              (_roomOnlineStatus[room.roomLink] ?? false);
          final unreadCount = roomCode == null
              ? 0
              : localDatabase.unreadCountForRoom(roomCode);
          final currentRoomAvatar =
              isOnline &&
                  signaling.chatRoomName == room.roomName &&
                  signaling.chatRoomCode == roomCode
              ? signaling.chatRoomAvatarUrl
              : null;
          final avatarPath = isOnline
              ? currentRoomAvatar ?? room.avatar
              : room.avatar;
          final avatarUri = Uri.tryParse(avatarPath ?? '');
          final ImageProvider? avatarImage;
          if (avatarUri == null || avatarPath == null) {
            avatarImage = null;
          } else if (avatarUri.scheme == 'http' ||
              avatarUri.scheme == 'https') {
            avatarImage = isOnline ? NetworkImage(avatarUri.toString()) : null;
          } else if (avatarUri.scheme == 'file') {
            avatarImage = FileImage(File(avatarUri.toFilePath()));
          } else if (avatarUri.scheme == 'data') {
            final imageData = RegExp(
              r'^data:image/(?:jpeg|png);base64,([A-Za-z0-9+/=_-]+)$',
              caseSensitive: false,
            ).firstMatch(avatarPath);
            if (imageData == null) {
              avatarImage = null;
            } else {
              ImageProvider? dataAvatar;
              try {
                dataAvatar = MemoryImage(
                  base64.decode(base64.normalize(imageData.group(1)!)),
                );
              } on FormatException {
                dataAvatar = null;
              }
              avatarImage = dataAvatar;
            }
          } else if (avatarUri.scheme.isEmpty ||
              RegExp(r'^[A-Za-z]:[\\/]').hasMatch(avatarPath)) {
            avatarImage = FileImage(File(avatarPath));
          } else {
            avatarImage = null;
          }
          final latestMessage =
              signaling.lastChatRoomMessageFor(room.roomName)?.text ??
              room.lastMessage;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onSecondaryTapUp: isDesktop
                ? (details) => _showDesktopRoomMenu(room, details)
                : null,
            onLongPress: isDesktop ? null : () => _showMobileRoomMenu(room),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: CircleAvatar(
                radius: 28,
                backgroundImage: avatarImage,
                child: avatarImage == null
                    ? const Icon(Icons.forum_rounded)
                    : null,
              ),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            room.roomName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isOnline ? Colors.green : Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (unreadCount > 0)
                    Container(
                      constraints: const BoxConstraints(minWidth: 24),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.error,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        unreadCount > 99 ? '99+' : '$unreadCount',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colorScheme.onError,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: room.isHost
                          ? colorScheme.primary.withValues(alpha: 0.15)
                          : Colors.green.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: room.isHost ? colorScheme.primary : Colors.green,
                      ),
                    ),
                    child: Text(
                      room.isHost ? l10n.hostedRoom : l10n.joinedRoom,
                      style: TextStyle(
                        color: room.isHost ? colorScheme.primary : Colors.green,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              subtitle: Text(
                latestMessage ?? room.description ?? room.roomLink,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: _isStartingRoom ? null : () => _openSavedChatRoom(room),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAddChatTab({Key? key, required bool isWide}) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final isPersian = Localizations.localeOf(context).languageCode == 'fa';
    final createGroupLabel = isPersian ? 'ساخت چت' : 'Create Group';
    final joinGroupLabel = isPersian ? 'جوین شدن' : 'Join Group';
    final createButtonLabel = isPersian ? 'ساختن' : 'Create';
    final joinButtonLabel = isPersian ? 'پیوستن' : 'Join';
    final profilePictureLabel = isPersian
        ? 'انتخاب تصویر گروه (اختیاری)'
        : 'Select Profile Picture (optional)';
    final inviteLinkHint = isPersian
        ? 'پیوند دعوت را وارد کنید'
        : 'Paste invite link';

    Widget groupModeOption({required bool create}) {
      final selected = _isCreatingGroup == create;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _isCreatingGroup = create),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              create ? createGroupLabel : joinGroupLabel,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: selected ? Colors.white : colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      );
    }

    final createView = Column(
      key: const ValueKey('create-group-form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Column(
            children: [
              GestureDetector(
                onTap: _isPickingAvatar ? null : _selectGroupAvatar,
                child: SizedBox(
                  width: 100,
                  height: 100,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CircleAvatar(
                        radius: 50,
                        backgroundColor: colorScheme.surfaceContainerHighest,
                        backgroundImage: _selectedGroupAvatarPath == null
                            ? null
                            : FileImage(File(_selectedGroupAvatarPath!)),
                        child: _selectedGroupAvatarPath != null
                            ? null
                            : _isPickingAvatar
                            ? const SizedBox.square(
                                dimension: 28,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                ),
                              )
                            : Icon(
                                Icons.person_rounded,
                                size: 44,
                                color: colorScheme.onSurfaceVariant,
                              ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: CircleAvatar(
                          radius: 18,
                          backgroundColor: colorScheme.primary,
                          foregroundColor: colorScheme.onPrimary,
                          child: const Icon(Icons.add_rounded, size: 22),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                profilePictureLabel,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _chatRoomNameController,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: '${l10n.groupName} *',
            prefixIcon: const Icon(Icons.groups_outlined),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _chatDescriptionController,
          textCapitalization: TextCapitalization.sentences,
          maxLines: 3,
          minLines: 2,
          decoration: InputDecoration(
            labelText: l10n.groupDescription,
            prefixIcon: const Icon(Icons.description_outlined),
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed:
              _isStartingRoom || _isLoadingUsername || _displayName == null
              ? null
              : () => _hostChatRoom(
                  description: _chatDescriptionController.text.trim().isEmpty
                      ? null
                      : _chatDescriptionController.text.trim(),
                  avatar: _selectedGroupAvatarPath,
                ),
          icon: _isStartingRoom
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.add_rounded),
          label: Text(createButtonLabel),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
    final joinView = Column(
      key: const ValueKey('join-group-form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _chatRoomLinkController,
          textCapitalization: TextCapitalization.none,
          decoration: InputDecoration(
            labelText: l10n.roomLink,
            hintText: inviteLinkHint,
            prefixIcon: const Icon(Icons.link_rounded),
          ),
        ),
        if (_isJoiningChatRoom) ...[
          const SizedBox(height: 16),
          Text(
            l10n.chatRoomApprovalPending,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed:
              _isStartingRoom || _isLoadingUsername || _displayName == null
              ? null
              : () => _joinChatRoom(),
          icon: _isJoiningChatRoom
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.login_rounded),
          label: Text(joinButtonLabel),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );

    return SingleChildScrollView(
      key: key,
      padding: EdgeInsets.all(isWide ? 32 : 0),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isWide ? 500 : double.infinity),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: isWide ? 0 : 32),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: SizedBox(
                    height: 48,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AnimatedAlign(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeInOut,
                          alignment: _isCreatingGroup
                              ? AlignmentDirectional.centerStart
                              : AlignmentDirectional.centerEnd,
                          child: FractionallySizedBox(
                            widthFactor: 0.5,
                            heightFactor: 1,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.green.shade700,
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            groupModeOption(create: true),
                            groupModeOption(create: false),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: EdgeInsets.all(isWide ? 32 : 20),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: animation.drive(
                          Tween<Offset>(
                            begin: const Offset(0, 0.04),
                            end: Offset.zero,
                          ).chain(CurveTween(curve: Curves.easeOutCubic)),
                        ),
                        child: child,
                      ),
                    ),
                    child: _isCreatingGroup ? createView : joinView,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Basic responsive chat nav bar (no tab animations yet).
  Widget _buildBottomNavBar() {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: SizedBox(
        height: 48,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              alignment: _chatTabIndex == 0
                  ? AlignmentDirectional.centerStart
                  : AlignmentDirectional.centerEnd,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                _buildNavTab(
                  index: 0,
                  icon: Icons.chat_bubble_outline_rounded,
                  activeIcon: Icons.chat_bubble_rounded,
                  label: l10n.chatsTab,
                ),
                _buildNavTab(
                  index: 1,
                  icon: Icons.add_circle_outline_rounded,
                  activeIcon: Icons.add_circle_rounded,
                  label: l10n.addTab,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavTab({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final selected = _chatTabIndex == index;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _chatTabIndex = index),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                selected ? activeIcon : icon,
                size: 22,
                color: selected
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: selected
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 72,
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: 16,
            top: 6,
            bottom: 6,
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _isLoadingUsername ? null : _editDisplayName,
            child: CircleAvatar(
              backgroundColor: Theme.of(context).brightness == Brightness.dark
                  ? Colors.indigo.shade700
                  : Colors.indigo.shade100,
              foregroundColor: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white
                  : Colors.indigo.shade900,
              child: const Icon(Icons.person),
            ),
          ),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.graphic_eq_rounded,
              size: 28,
              color: colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Text(l10n.appTitle),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: l10n.settings,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
            icon: const Icon(Icons.settings_rounded),
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: animation.drive(
              Tween<Offset>(
                begin: const Offset(0, 0.035),
                end: Offset.zero,
              ).chain(CurveTween(curve: Curves.easeOutCubic)),
            ),
            child: child,
          ),
        ),
        child: LayoutBuilder(
          key: ValueKey(_isChatMode),
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 600;
            final isDesktop = constraints.maxWidth > 800;

            // 1. Chat mode.
            if (_isChatMode) {
              if (isDesktop) {
                final chatsPane = SafeArea(
                  key: const ValueKey('chats-pane'),
                  child: Row(
                    textDirection: TextDirection.ltr,
                    children: [
                      SizedBox(
                        width: constraints.maxWidth * 0.25,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                              child: _buildModeSwitch(),
                            ),
                            const SizedBox(height: 16),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: _buildChatsTab(),
                              ),
                            ),
                            _buildBottomNavBar(),
                          ],
                        ),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(
                        child: Shortcuts(
                          shortcuts: <LogicalKeySet, Intent>{
                            LogicalKeySet(LogicalKeyboardKey.escape):
                                _CloseActiveChatIntent(),
                          },
                          child: Actions(
                            actions: <Type, Action<Intent>>{
                              _CloseActiveChatIntent:
                                  CallbackAction<_CloseActiveChatIntent>(
                                    onInvoke: (_) {
                                      unawaited(_closeActiveChatPane());
                                      return null;
                                    },
                                  ),
                            },
                            child: Focus(
                              autofocus: true,
                              child: _buildActiveChatPane(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
                final addPane = SafeArea(
                  key: const ValueKey('add-pane'),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: _buildAddChatTab(
                        key: const ValueKey('add-chat-form'),
                        isWide: true,
                      ),
                    ),
                  ),
                );
                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: animation.drive(
                        Tween<Offset>(
                          begin: const Offset(0.035, 0),
                          end: Offset.zero,
                        ).chain(CurveTween(curve: Curves.easeOutCubic)),
                      ),
                      child: child,
                    ),
                  ),
                  child: _chatTabIndex == 1 ? addPane : chatsPane,
                );
              }
              // Mobile: mode switch fixed on top, active page below.
              return SafeArea(
                child: Column(
                  children: [
                    if (_chatTabIndex == 0)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: _buildModeSwitch(),
                      ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: animation.drive(
                              Tween<Offset>(
                                begin: const Offset(0, 0.04),
                                end: Offset.zero,
                              ).chain(CurveTween(curve: Curves.easeOutCubic)),
                            ),
                            child: child,
                          ),
                        ),
                        child: _chatTabIndex == 0
                            ? _buildChatsTab(key: const ValueKey('chats-tab'))
                            : _buildAddChatTab(
                                key: const ValueKey('add-tab'),
                                isWide: false,
                              ),
                      ),
                    ),
                  ],
                ),
              );
            }

            // 2. Voice mode (existing UI).
            return SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 12),
                        Text(
                          _displayName == null
                              ? l10n.homeTagline
                              : l10n.welcomeUser(_displayName!),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.homeDescription,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 24),
                        _buildModeSwitch(),
                        const SizedBox(height: 24),

                        if (!_isChatMode)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    l10n.roomSettings,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge,
                                  ),
                                  const SizedBox(height: 16),
                                  RawAutocomplete<String>(
                                    textEditingController: _hostIpController,
                                    focusNode: _hostIpFocusNode,
                                    optionsBuilder: (textEditingValue) {
                                      final query = textEditingValue.text
                                          .trim();
                                      if (query.isEmpty) return _savedIps;
                                      return _savedIps.where(
                                        (ip) => ip.toLowerCase().contains(
                                          query.toLowerCase(),
                                        ),
                                      );
                                    },
                                    onSelected: (ip) {
                                      _hostIpController
                                        ..text = ip
                                        ..selection = TextSelection.collapsed(
                                          offset: ip.length,
                                        );
                                      FocusScope.of(context).unfocus();
                                    },
                                    fieldViewBuilder:
                                        (
                                          context,
                                          textEditingController,
                                          focusNode,
                                          onFieldSubmitted,
                                        ) => TextField(
                                          controller: textEditingController,
                                          focusNode: focusNode,
                                          keyboardType: TextInputType.number,
                                          textInputAction: TextInputAction.next,
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(
                                              RegExp(r'[0-9.]'),
                                            ),
                                          ],
                                          decoration: InputDecoration(
                                            labelText: l10n.hostIp,
                                            hintText: l10n.hostIpHint,
                                            prefixIcon: const Icon(
                                              Icons.computer_rounded,
                                            ),
                                          ),
                                          onSubmitted: (_) =>
                                              onFieldSubmitted(),
                                        ),
                                    optionsViewBuilder:
                                        (context, onSelected, options) {
                                          final ips = options.toList();
                                          return Align(
                                            alignment:
                                                AlignmentDirectional.topStart,
                                            child: Material(
                                              elevation: 4,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              child: ConstrainedBox(
                                                constraints:
                                                    const BoxConstraints(
                                                      maxHeight: 220,
                                                    ),
                                                child: ListView.builder(
                                                  padding: EdgeInsets.zero,
                                                  shrinkWrap: true,
                                                  itemCount: ips.length,
                                                  itemBuilder: (context, index) {
                                                    final ip = ips[index];
                                                    return ListTile(
                                                      dense: true,
                                                      leading: const Icon(
                                                        Icons.computer_rounded,
                                                      ),
                                                      title: Text(ip),
                                                      onTap: () =>
                                                          onSelected(ip),
                                                    );
                                                  },
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                  ),
                                  const SizedBox(height: 16),
                                  TextField(
                                    controller: _portController,
                                    keyboardType: TextInputType.number,
                                    textInputAction: TextInputAction.done,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(5),
                                    ],
                                    decoration: InputDecoration(
                                      labelText: l10n.port,
                                      prefixIcon: const Icon(
                                        Icons.settings_ethernet_rounded,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (!_isChatMode) const SizedBox(height: 16),

                        if (!_isChatMode)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    l10n.turnConfigs,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge,
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          onPressed: _addTurnConfig,
                                          icon: const Icon(Icons.add_rounded),
                                          label: Text(l10n.addTurnConfig),
                                        ),
                                      ),
                                      if (_selectedTurnConfigIndex != null) ...[
                                        const SizedBox(width: 12),
                                        OutlinedButton(
                                          onPressed: _deleteSelectedTurnConfig,
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: colorScheme.error,
                                            side: BorderSide(
                                              color: colorScheme.error,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 12,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 20,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  if (_turnConfigs.isEmpty)
                                    Text(
                                      l10n.noTurnConfigs,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                    ),
                                  for (final index in List<int>.generate(
                                    _showAllTurnConfigs
                                        ? _turnConfigs.length
                                        : _turnConfigs.length
                                              .clamp(0, 2)
                                              .toInt(),
                                    (index) => index,
                                  ))
                                    Card(
                                      margin: const EdgeInsets.only(top: 8),
                                      color: _selectedTurnConfigIndex == index
                                          ? colorScheme.secondaryContainer
                                          : null,
                                      child: ListTile(
                                        onTap: () => _selectTurnConfig(index),
                                        leading: Icon(
                                          _selectedTurnConfigIndex == index
                                              ? Icons.radio_button_checked
                                              : Icons.radio_button_unchecked,
                                          color:
                                              _selectedTurnConfigIndex == index
                                              ? colorScheme.primary
                                              : colorScheme.onSurfaceVariant,
                                        ),
                                        title: Text(_turnConfigs[index].name),
                                        subtitle: Text(
                                          _turnConfigs[index].turnUrl,
                                        ),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              tooltip:
                                                  'Edit ${_turnConfigs[index].name}',
                                              onPressed: () =>
                                                  _editTurnConfig(index),
                                              icon: const Icon(
                                                Icons.edit_outlined,
                                              ),
                                            ),
                                            const Icon(Icons.dns_outlined),
                                          ],
                                        ),
                                      ),
                                    ),
                                  if (_turnConfigs.length > 2)
                                    TextButton(
                                      onPressed: () => setState(
                                        () => _showAllTurnConfigs =
                                            !_showAllTurnConfigs,
                                      ),
                                      child: Text(
                                        _showAllTurnConfigs
                                            ? l10n.showLess
                                            : l10n.showMore,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),

                        if (!_isChatMode && isWide) ...[
                          const SizedBox(height: 24),
                          Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 400),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  FilledButton.icon(
                                    onPressed:
                                        _isStartingRoom ||
                                            _isLoadingUsername ||
                                            _displayName == null
                                        ? null
                                        : _hostRoom,
                                    icon: _isLoadingUsername || _isStartingRoom
                                        ? const SizedBox.square(
                                            dimension: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.add_rounded),
                                    label: Text(
                                      _isLoadingUsername
                                          ? l10n.loading
                                          : _isStartingRoom
                                          ? l10n.starting
                                          : l10n.hostRoom,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  OutlinedButton.icon(
                                    onPressed:
                                        _isStartingRoom ||
                                            _isLoadingUsername ||
                                            _displayName == null
                                        ? null
                                        : _joinRoom,
                                    icon: const Icon(Icons.login_rounded),
                                    label: Text(
                                      l10n.joinRoom,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                        if (!_isChatMode && !isWide) ...[
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed:
                                      _isStartingRoom ||
                                          _isLoadingUsername ||
                                          _displayName == null
                                      ? null
                                      : _hostRoom,
                                  icon: _isLoadingUsername || _isStartingRoom
                                      ? const SizedBox.square(
                                          dimension: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.add_rounded),
                                  label: Text(
                                    _isLoadingUsername
                                        ? l10n.loading
                                        : _isStartingRoom
                                        ? l10n.starting
                                        : l10n.hostRoom,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed:
                                      _isStartingRoom ||
                                          _isLoadingUsername ||
                                          _displayName == null
                                      ? null
                                      : _joinRoom,
                                  icon: const Icon(Icons.login_rounded),
                                  label: Text(
                                    l10n.joinRoom,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),

      bottomNavigationBar: !_isChatMode
          ? null
          : MediaQuery.sizeOf(context).width > 800
          ? _chatTabIndex == 1
                ? SafeArea(
                    top: false,
                    child: SizedBox(
                      height: 72,
                      child: Center(
                        child: SizedBox(
                          width: MediaQuery.sizeOf(context).width * 0.4,
                          child: _buildBottomNavBar(),
                        ),
                      ),
                    ),
                  )
                : null
          : SafeArea(top: false, child: _buildBottomNavBar()),
    );
  }
}

class _UsernameDialog extends StatefulWidget {
  const _UsernameDialog({required this.preferences, this.initialName});

  final SharedPreferences preferences;
  final String? initialName;

  @override
  State<_UsernameDialog> createState() => _UsernameDialogState();
}

class _JoinApprovalDialog extends StatefulWidget {
  const _JoinApprovalDialog({required this.signaling});

  final SignalingService signaling;

  @override
  State<_JoinApprovalDialog> createState() => _JoinApprovalDialogState();
}

class _JoinApprovalDialogState extends State<_JoinApprovalDialog> {
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    widget.signaling.addListener(_handleSignalingUpdate);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _handleSignalingUpdate();
    });
  }

  @override
  void dispose() {
    widget.signaling.removeListener(_handleSignalingUpdate);
    super.dispose();
  }

  void _handleSignalingUpdate() {
    if (!mounted || _isDismissing) return;
    if (widget.signaling.joinApproved) {
      _dismiss(true);
    } else if (widget.signaling.joinRejected ||
        widget.signaling.roomClosed ||
        widget.signaling.errorMessage != null) {
      _dismiss(false);
    }
  }

  void _dismiss(bool approved) {
    if (!mounted || _isDismissing) return;
    _isDismissing = true;
    FocusManager.instance.primaryFocus?.unfocus();
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop(approved);
  }

  Future<void> _cancelRequest() async {
    final l10n = AppLocalizations.of(context)!;
    try {
      await widget.signaling.cancelJoinRequest();
      if (mounted) _dismiss(false);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.cancelRequestError('$error'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 20),
          Text(l10n.waitingApproval),
        ],
      ),
      actions: [
        TextButton(onPressed: _cancelRequest, child: Text(l10n.cancelRequest)),
      ],
    );
  }
}

class _UsernameDialogState extends State<_UsernameDialog> {
  final _controller = TextEditingController();
  String? _errorMessage;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _controller.text = widget.initialName ?? '';
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    final l10n = AppLocalizations.of(context)!;
    final name = _controller.text.trim();
    if (name.isEmpty || name.length > 40) {
      setState(() => _errorMessage = l10n.nameLengthError);
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      final saved = await widget.preferences.setString('display_name', name);
      if (!saved) {
        throw StateError('The name could not be saved.');
      }
      if (!mounted) return;
      Navigator.of(context).pop(name);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = l10n.nameSaveError('$error');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(l10n.profileNamePrompt),
        content: TextField(
          controller: _controller,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _saveName(),
          decoration: InputDecoration(
            labelText: l10n.displayName,
            errorText: _errorMessage,
          ),
        ),
        actions: [
          FilledButton(
            onPressed: _isSaving ? null : _saveName,
            child: _isSaving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.save),
          ),
        ],
      ),
    );
  }
}

class _DesktopAvatarCropDialog extends StatefulWidget {
  const _DesktopAvatarCropDialog({required this.imagePath});

  final String imagePath;

  @override
  State<_DesktopAvatarCropDialog> createState() =>
      _DesktopAvatarCropDialogState();
}

class _DesktopAvatarCropDialogState extends State<_DesktopAvatarCropDialog> {
  static const _cropSide = 320.0;
  ui.Image? _image;
  double _zoom = 1;
  Offset _pan = Offset.zero;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_loadImage());
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _loadImage() async {
    try {
      final codec = await ui.instantiateImageCodec(
        await File(widget.imagePath).readAsBytes(),
      );
      try {
        final frame = await codec.getNextFrame();
        if (!mounted) {
          frame.image.dispose();
          return;
        }
        setState(() {
          _image = frame.image;
          _isLoading = false;
        });
      } finally {
        codec.dispose();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = '$error';
      });
    }
  }

  double _baseScale(ui.Image image) =>
      math.max(_cropSide / image.width, _cropSide / image.height);

  Offset _clampPan(ui.Image image, double zoom, Offset pan) {
    final scale = _baseScale(image) * zoom;
    final maxX = math.max(0.0, (image.width * scale - _cropSide) / 2);
    final maxY = math.max(0.0, (image.height * scale - _cropSide) / 2);
    return Offset(
      pan.dx.clamp(-maxX, maxX).toDouble(),
      pan.dy.clamp(-maxY, maxY).toDouble(),
    );
  }

  Future<Uint8List> _createCropBytes(ui.Image image) async {
    final scale = _baseScale(image) * _zoom;
    final sourceSide = _cropSide / scale;
    final left = (image.width / 2 - (_cropSide / 2 + _pan.dx) / scale)
        .clamp(0.0, image.width - sourceSide)
        .toDouble();
    final top = (image.height / 2 - (_cropSide / 2 + _pan.dy) / scale)
        .clamp(0.0, image.height - sourceSide)
        .toDouble();
    final outputSide = math.min(1024, sourceSide.round()).clamp(1, 1024);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawImageRect(
      image,
      ui.Rect.fromLTWH(left, top, sourceSide, sourceSide),
      ui.Rect.fromLTWH(0, 0, outputSide.toDouble(), outputSide.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.high,
    );
    final cropped = await recorder.endRecording().toImage(
      outputSide,
      outputSide,
    );
    try {
      final data = await cropped.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) {
        throw StateError('The selected image could not be cropped.');
      }
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      cropped.dispose();
    }
  }

  Future<void> _saveCrop() async {
    final image = _image;
    if (image == null || _isSaving) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      final bytes = await _createCropBytes(image);
      if (mounted) Navigator.of(context).pop(bytes);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = '$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPersian = Localizations.localeOf(context).languageCode == 'fa';
    final l10n = AppLocalizations.of(context)!;
    final cropSide = math.min(_cropSide, MediaQuery.sizeOf(context).width - 72);
    final image = _image;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isPersian ? 'تنظیم تصویر گروه' : 'Adjust group picture',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                isPersian
                    ? 'برای جابه‌جایی بکشید و برای بزرگ‌نمایی از نوار استفاده کنید.'
                    : 'Drag to reposition, then use the slider to zoom.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              if (_isLoading)
                SizedBox(
                  width: cropSide,
                  height: cropSide,
                  child: const Center(child: CircularProgressIndicator()),
                )
              else if (image == null)
                SizedBox(
                  width: cropSide,
                  child: Text(
                    _error ?? 'The selected image could not be loaded.',
                    textAlign: TextAlign.center,
                  ),
                )
              else
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: _isSaving
                      ? null
                      : (details) => setState(
                          () => _pan = _clampPan(
                            image,
                            _zoom,
                            _pan + details.delta,
                          ),
                        ),
                  child: CustomPaint(
                    size: Size.square(cropSide),
                    painter: _CircleCropPreviewPainter(
                      image: image,
                      viewportSide: cropSide,
                      zoom: _zoom,
                      pan: _pan,
                      baseScale: _baseScale(image),
                    ),
                  ),
                ),
              if (image != null) ...[
                Slider(
                  value: _zoom,
                  min: 1,
                  max: 4,
                  onChanged: _isSaving
                      ? null
                      : (zoom) => setState(() {
                          _zoom = zoom;
                          _pan = _clampPan(image, zoom, _pan);
                        }),
                ),
              ],
              if (_error != null && !_isLoading) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: Text(l10n.cancel),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: image == null || _isSaving ? null : _saveCrop,
                    child: _isSaving
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(l10n.save),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircleCropPreviewPainter extends CustomPainter {
  const _CircleCropPreviewPainter({
    required this.image,
    required this.viewportSide,
    required this.zoom,
    required this.pan,
    required this.baseScale,
  });

  final ui.Image image;
  final double viewportSide;
  final double zoom;
  final Offset pan;
  final double baseScale;

  @override
  void paint(Canvas canvas, Size size) {
    final viewport = Rect.fromLTWH(0, 0, viewportSide, viewportSide);
    canvas.drawColor(Colors.black, BlendMode.src);
    canvas.save();
    canvas.clipPath(Path()..addOval(viewport));
    final scale = baseScale * zoom;
    final destination = Rect.fromCenter(
      center: Offset(viewportSide / 2 + pan.dx, viewportSide / 2 + pan.dy),
      width: image.width * scale,
      height: image.height * scale,
    );
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      destination,
      Paint()..filterQuality = FilterQuality.high,
    );
    canvas.restore();
    canvas.drawOval(
      viewport,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_CircleCropPreviewPainter oldDelegate) =>
      oldDelegate.image != image ||
      oldDelegate.viewportSide != viewportSide ||
      oldDelegate.zoom != zoom ||
      oldDelegate.pan != pan ||
      oldDelegate.baseScale != baseScale;
}
