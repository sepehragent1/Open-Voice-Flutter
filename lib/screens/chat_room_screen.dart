import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../services/chat_room_link.dart';
import '../services/signaling_service.dart';

class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({
    required this.roomName,
    required this.username,
    required this.roomLink,
    required this.isHost,
    this.roomDescription,
    this.isOffline = false,
    this.alwaysShowExternalLink = false,
    this.leaveOnDispose = true,
    super.key,
  });

  final String roomName;
  final String username;
  final String roomLink;
  final bool isHost;
  final String? roomDescription;

  /// Host unreachable: show saved history only and disable sending.
  final bool isOffline;

  /// Desktop split view: keep the external-link (cloud) affordance visible
  /// even before a public IP has been configured.
  final bool alwaysShowExternalLink;

  /// When false (desktop split view), leaving is managed by the parent flow.
  final bool leaveOnDispose;

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen>
    with SingleTickerProviderStateMixin {
  final _messageController = TextEditingController();
  final FocusNode _messageFocusNode = FocusNode();
  late final SignalingService _signaling;
  String? _lastShownError;
  static const double _nearBottomThreshold = 120;
  final ScrollController _scrollController = ScrollController();
  bool _isNearBottom = true;
  int _unseenCount = 0;
  int _lastKnownMessageCount = 0;
  String? _roomCode;
  int? _firstUnreadMessageIndex;
  List<ChatMessage> _offlineMessages = const [];
  Offset _dragOffset = Offset.zero;
  late final AnimationController _swipeController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );

  @override
  void initState() {
    super.initState();
    _signaling = context.read<SignalingService>()..addListener(_onChatUpdated);
    _roomCode = ChatRoomLink.tryParse(widget.roomLink)?.code;
    if (_roomCode case final roomCode?) {
      _signaling.setActiveChatRoomView(roomCode);
      unawaited(_initializeUnreadDivider(roomCode));
    }
    _lastShownError = _signaling.errorMessage;
    _lastKnownMessageCount = _signaling.chatRoomMessages.length;
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollToBottom(animated: false);
    });
  }

  @override
  void dispose() {
    _signaling.removeListener(_onChatUpdated);
    final roomCode = _roomCode;
    if (roomCode != null) {
      _signaling.clearActiveChatRoomView(roomCode);
    }
    _swipeController.dispose();
    _scrollController.dispose();
    _messageController.dispose();
    _messageFocusNode.dispose();
    if (widget.leaveOnDispose && !widget.isOffline) {
      unawaited(_signaling.leaveChatRoom());
    }
    super.dispose();
  }

  Future<void> _initializeUnreadDivider(String roomCode) async {
    final isConnectedRoom =
        !widget.isOffline && _signaling.chatRoomCode == roomCode;
    final messages = isConnectedRoom
        ? _signaling.chatRoomMessages
        : await _signaling.loadRoomHistorySnapshot(widget.roomName);
    if (widget.isOffline && mounted) {
      setState(() => _offlineMessages = messages);
    }
    final firstUnreadIndex = await _signaling.markChatRoomRead(
      roomCode: roomCode,
      messageCount: messages.length,
    );
    if (mounted) {
      setState(() => _firstUnreadMessageIndex = firstUnreadIndex);
    }
  }

  void _onChatUpdated() {
    if (!mounted) return;
    final messages = _signaling.chatRoomMessages;
    final newCount = messages.length - _lastKnownMessageCount;
    _lastKnownMessageCount = messages.length;
    if (newCount > 0 && !_isNearBottom) {
      _unseenCount += newCount;
    }
    final shouldAutoScroll = newCount > 0 && _isNearBottom;
    setState(() {});
    if (shouldAutoScroll) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollToBottom(animated: true);
      });
    }
    final error = _signaling.errorMessage;
    if (error == null || error == _lastShownError) return;
    _lastShownError = error;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context)!.requestFailed(error)),
      ),
    );
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final nearBottom =
        _scrollController.position.maxScrollExtent - _scrollController.offset <=
        _nearBottomThreshold;
    if (nearBottom != _isNearBottom || (nearBottom && _unseenCount > 0)) {
      setState(() {
        _isNearBottom = nearBottom;
        if (nearBottom) _unseenCount = 0;
      });
    }
  }

  void _scrollToBottom({required bool animated}) {
    if (!_scrollController.hasClients) return;
    final target = _scrollController.position.maxScrollExtent;
    if (animated) {
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(target);
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text;
    if (text.trim().isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    try {
      await _signaling.sendChatText(text);
      _messageController.clear();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.couldNotSendChatMessage('$error'))),
      );
    }
  }

  KeyEventResult _handleChatInputKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter)) {
      _handleEnterKey();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Interactive swipe: the whole screen follows the finger rightwards.
  /// Mobile only (the screen is a pushed route there); the desktop split
  /// view passes `null` instead.
  void _handleSwipeDragUpdate(DragUpdateDetails details) {
    if (_swipeController.isAnimating) _swipeController.stop();
    final dx = _dragOffset.dx + details.delta.dx;
    if (dx <= 0) {
      if (_dragOffset.dx != 0) setState(() => _dragOffset = Offset.zero);
      return;
    }
    setState(() => _dragOffset = Offset(dx, 0));
  }

  /// Release: past half the screen (or a strong fling) -> animate away and
  /// close; otherwise animate back to the resting position.
  void _handleSwipeDragEnd(DragEndDetails details) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final dismiss =
        _dragOffset.dx > screenWidth / 2 ||
        (details.primaryVelocity ?? 0) > 800;
    final start = _dragOffset.dx;
    final target = dismiss ? screenWidth : 0.0;
    final animation = Tween<double>(begin: start, end: target).animate(
      CurvedAnimation(parent: _swipeController, curve: Curves.easeOutCubic),
    );
    void tick() {
      if (mounted) setState(() => _dragOffset = Offset(animation.value, 0));
    }

    _swipeController
      ..reset()
      ..addListener(tick)
      ..forward().whenComplete(() {
        _swipeController.removeListener(tick);
        // Guard against a premature pop if the user grabbed the screen
        // again and cancelled this animation via stop().
        if (mounted && dismiss && animation.value >= screenWidth - 0.5) {
          Navigator.of(context).pop();
        }
      });
  }

  void _insertNewline() {
    final value = _messageController.value;
    final selection = value.selection;
    final start = selection.start < 0 ? value.text.length : selection.start;
    final end = selection.end < 0 ? value.text.length : selection.end;
    final updated = value.text.replaceRange(start, end, '\n');
    _messageController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + 1),
    );
  }

  /// Handles hardware Enter: send, unless Shift is held (then newline).
  void _handleEnterKey() {
    if (HardwareKeyboard.instance.isShiftPressed) {
      _insertNewline();
    } else {
      _sendMessage();
      _messageFocusNode.requestFocus();
    }
  }

  static const _tehranOffset = Duration(hours: 3, minutes: 30);

  /// HH:mm in Iran Standard Time (UTC+3:30). Iran abolished DST in 2022,
  /// so this fixed offset is always correct for Asia/Tehran.
  String _formatTehranTime(DateTime timestamp) {
    final tehranTime = timestamp.toUtc().add(_tehranOffset);
    final hours = tehranTime.hour.toString().padLeft(2, '0');
    final minutes = tehranTime.minute.toString().padLeft(2, '0');
    return '$hours:$minutes';
  }

  DateTime _tehranDate(DateTime timestamp) {
    final tehranTime = timestamp.toUtc().add(_tehranOffset);
    return DateTime(tehranTime.year, tehranTime.month, tehranTime.day);
  }

  bool _isNewDay(List<ChatMessage> messages, int index) {
    if (index == 0) return true;
    final previous = _tehranDate(messages[index - 1].timestamp);
    final current = _tehranDate(messages[index].timestamp);
    return previous != current;
  }

  String _formatTehranDate(DateTime timestamp) {
    final tehranTime = timestamp.toUtc().add(_tehranOffset);
    final today = _tehranDate(DateTime.now());
    final messageDate = _tehranDate(timestamp);
    final l10n = AppLocalizations.of(context)!;
    if (messageDate == today) return l10n.today;
    if (messageDate == today.subtract(const Duration(days: 1))) {
      return l10n.yesterday;
    }
    final month = tehranTime.month.toString().padLeft(2, '0');
    final day = tehranTime.day.toString().padLeft(2, '0');
    return '$day/$month/${tehranTime.year}';
  }

  Widget _buildDateSeparator(String label) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }

  Widget _buildUnreadMessagesDivider(String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          const Expanded(child: Divider(color: Colors.red, thickness: 1)),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.red,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const Expanded(child: Divider(color: Colors.red, thickness: 1)),
        ],
      ),
    );
  }

  Future<void> _approveRequest(ChatJoinRequest request) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      await _signaling.approveChatJoinRequest(request.id);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.requestFailed('$error'))));
    }
  }

  Future<void> _rejectRequest(ChatJoinRequest request) async {
    await _signaling.rejectChatJoinRequest(request.id);
  }

  Future<void> _copyRoomLink() async {
    await Clipboard.setData(ClipboardData(text: widget.roomLink));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.roomLinkCopied)),
    );
  }

  Future<void> _copyExternalLink() async {
    final link = _signaling.chatRoomExternalLink;
    if (link == null) return;
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.externalLinkCopied)),
    );
  }

  Future<void> _showDesktopMessageMenu(
    ChatMessage message,
    TapUpDetails details,
  ) async {
    final screenSize = MediaQuery.sizeOf(context);
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        details.globalPosition.dx,
        details.globalPosition.dy,
        screenSize.width - details.globalPosition.dx,
        screenSize.height - details.globalPosition.dy,
      ),
      items: [
        PopupMenuItem(
          value: 'copy',
          child: Text(AppLocalizations.of(context)!.copyText),
        ),
      ],
    );
    if (action == 'copy') await _copyMessageText(message.text);
  }

  Future<void> _showMobileMessageMenu(ChatMessage message) async {
    final shouldCopy = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 12,
          ),
          leading: const Icon(Icons.copy_rounded),
          title: Text(AppLocalizations.of(context)!.copyText),
          onTap: () => Navigator.of(sheetContext).pop(true),
        ),
      ),
    );
    if (shouldCopy == true) await _copyMessageText(message.text);
  }

  Future<void> _copyMessageText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        width: 200,
        content: Text(AppLocalizations.of(context)!.textCopied),
      ),
    );
  }

  void _showEditRoomDialog(BuildContext context) {
    final nameController = TextEditingController(text: _signaling.chatRoomName);
    final descController = TextEditingController(
      text: _signaling.chatRoomDescription ?? '',
    );
    final publicIpController = TextEditingController(
      text: _signaling.chatRoomPublicIp ?? '',
    );

    showDialog(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context)!;
        return AlertDialog(
          title: Text(l10n.editGroupInfo),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(labelText: l10n.groupName),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descController,
                decoration: InputDecoration(labelText: l10n.groupDescription),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: publicIpController,
                decoration: InputDecoration(
                  labelText: l10n.publicIpField,
                  hintText: l10n.publicIpHint,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            ElevatedButton(
              onPressed: () async {
                try {
                  await _signaling.updateChatRoomMetadata(
                    name: nameController.text,
                    description: descController.text,
                  );
                  _signaling.setChatRoomPublicIp(publicIpController.text);
                  if (context.mounted) Navigator.pop(context);
                } catch (error) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text('$error')));
                  }
                }
              },
              child: Text(l10n.save),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final signaling = context.watch<SignalingService>();
    final roomCode = ChatRoomLink.tryParse(widget.roomLink)?.code;
    final isCurrentRoom =
        roomCode != null && signaling.chatRoomCode == roomCode;
    final isOffline =
        widget.isOffline || !isCurrentRoom || !signaling.isHostOnline;
    final l10n = AppLocalizations.of(context)!;
    final messages = widget.isOffline
        ? _offlineMessages
        : signaling.chatRoomMessages;
    final pendingRequests = signaling.pendingChatJoinRequests;
    final colorScheme = Theme.of(context).colorScheme;
    final liveDescription = widget.isOffline
        ? null
        : signaling.chatRoomDescription?.trim();
    final savedDescription = widget.roomDescription?.trim();
    final description = liveDescription != null && liveDescription.isNotEmpty
        ? liveDescription
        : savedDescription;
    final headerSubtitle = description != null && description.isNotEmpty
        ? description
        : widget.roomLink;
    final externalLink = signaling.chatRoomExternalLink;
    final showCloudIcon =
        externalLink != null || (widget.alwaysShowExternalLink && !isOffline);
    return GestureDetector(
      onHorizontalDragUpdate: widget.leaveOnDispose
          ? _handleSwipeDragUpdate
          : null,
      onHorizontalDragEnd: widget.leaveOnDispose ? _handleSwipeDragEnd : null,
      child: Transform.translate(
        offset: _dragOffset,
        child: Scaffold(
          appBar: AppBar(
            leading: widget.leaveOnDispose ? const BackButton() : null,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isOffline
                      ? widget.roomName
                      : signaling.chatRoomName ?? widget.roomName,
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        headerSubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                    if (isOffline) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.15),
                          border: Border.all(color: Colors.red, width: 1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          l10n.offlineBadge,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            actions: [
              if (signaling.isChatRoomHost)
                IconButton(
                  icon: const Icon(Icons.edit),
                  onPressed: () => _showEditRoomDialog(context),
                  tooltip: l10n.editGroupInfo,
                ),
              IconButton(
                tooltip: l10n.copyLanLink,
                onPressed: _copyRoomLink,
                icon: const Icon(Icons.copy_rounded),
              ),
              if (showCloudIcon)
                IconButton(
                  tooltip: externalLink != null
                      ? l10n.copyExternalLink
                      : l10n.publicIpNotSet,
                  onPressed: externalLink != null ? _copyExternalLink : null,
                  icon: const Icon(Icons.cloud_upload_outlined),
                ),
              if (widget.isHost)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 16),
                  child: Icon(
                    Icons.wifi_tethering_rounded,
                    color: colorScheme.primary,
                  ),
                ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                if (isOffline)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.65,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.cloud_off_rounded,
                          size: 18,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.offlineReadOnly,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                if (!isOffline &&
                    signaling.isChatRoomHost &&
                    pendingRequests.isNotEmpty)
                  Card(
                    margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: Column(
                      children: [
                        for (final request in pendingRequests)
                          ListTile(
                            leading: const Icon(Icons.person_add_alt_1_rounded),
                            title: Text(l10n.wantsToJoin(request.displayName)),
                            trailing: Wrap(
                              spacing: 4,
                              children: [
                                IconButton(
                                  tooltip: l10n.approve,
                                  onPressed: () => _approveRequest(request),
                                  icon: const Icon(Icons.check_rounded),
                                ),
                                IconButton(
                                  tooltip: l10n.reject,
                                  onPressed: () => _rejectRequest(request),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                Expanded(
                  child: Stack(
                    children: [
                      if (messages.isEmpty)
                        Center(
                          child: Text(
                            l10n.noChatMessages,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        )
                      else
                        ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          itemCount: messages.length,
                          itemBuilder: (context, index) {
                            final message = messages[index];
                            final isLocal =
                                message.senderName == widget.username;
                            final screenWidth = MediaQuery.sizeOf(context)
                                .width;
                            final isDesktop = screenWidth > 800;
                            // 75% of screen on mobile; hard cap on desktop so
                            // unbreakable text cannot span the whole pane.
                            final maxBubbleWidth = screenWidth * 0.75 > 520
                                ? 520.0
                                : screenWidth * 0.75;
                            final messageText = Text(
                              message.text,
                              softWrap: true,
                              overflow: TextOverflow.clip,
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(fontSize: 15.5, height: 1.4),
                            );
                            return Column(
                              children: [
                                if (_isNewDay(messages, index))
                                  _buildDateSeparator(
                                    _formatTehranDate(message.timestamp),
                                  ),
                                if (index == _firstUnreadMessageIndex)
                                  _buildUnreadMessagesDivider(
                                    AppLocalizations.of(context)!
                                        .unreadMessages,
                                  ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 2,
                                  ),
                                  child: Align(
                                    // All bubbles on the "start" side: left in
                                    // LTR (English), right in RTL (Persian).
                                    // AlignmentDirectional flips automatically.
                                    alignment: AlignmentDirectional.centerStart,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onSecondaryTapUp: isDesktop
                                          ? (details) =>
                                                _showDesktopMessageMenu(
                                                  message,
                                                  details,
                                                )
                                          : null,
                                      onLongPress: isDesktop
                                          ? null
                                          : () =>
                                                _showMobileMessageMenu(message),
                                      child: IntrinsicWidth(
                                        child: ConstrainedBox(
                                          constraints: BoxConstraints(
                                            minWidth: 80,
                                            maxWidth: maxBubbleWidth,
                                          ),
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: isLocal
                                                  ? colorScheme.primaryContainer
                                                  : colorScheme
                                                        .surfaceContainerHighest,
                                              // Telegram-style tail on the "start"
                                              // side (flips with LTR/RTL).
                                              borderRadius: BorderRadius.only(
                                                topLeft: const Radius.circular(
                                                  16,
                                                ),
                                                topRight: const Radius.circular(
                                                  16,
                                                ),
                                                bottomLeft: Radius.circular(
                                                  Directionality.of(context) ==
                                                          TextDirection.rtl
                                                      ? 16
                                                      : 4,
                                                ),
                                                bottomRight: Radius.circular(
                                                  Directionality.of(context) ==
                                                          TextDirection.rtl
                                                      ? 4
                                                      : 16,
                                                ),
                                              ),
                                            ),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 16,
                                                    vertical: 10,
                                                  ),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                children: [
                                                  if (!isLocal) ...[
                                                    Text(
                                                      message.senderName,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .labelLarge
                                                          ?.copyWith(
                                                            color: colorScheme
                                                                .primary,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                    ),
                                                    const SizedBox(height: 4),
                                                  ],
                                                  if (isDesktop)
                                                    SelectionArea(
                                                      child: messageText,
                                                    )
                                                  else
                                                    messageText,
                                                  const SizedBox(height: 4),
                                                  Align(
                                                    alignment:
                                                        AlignmentDirectional
                                                            .centerEnd,
                                                    child: Text(
                                                      _formatTehranTime(
                                                        message.timestamp,
                                                      ),
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .labelSmall
                                                          ?.copyWith(
                                                            fontSize: 10,
                                                            color: colorScheme
                                                                .onSurfaceVariant
                                                                .withValues(
                                                                  alpha: 0.6,
                                                                ),
                                                          ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      Align(
                        alignment: AlignmentDirectional.bottomEnd,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: IgnorePointer(
                            ignoring: _isNearBottom,
                            child: AnimatedOpacity(
                              opacity: _isNearBottom ? 0 : 1,
                              duration: const Duration(milliseconds: 200),
                              child: FloatingActionButton.small(
                                backgroundColor:
                                    colorScheme.surfaceContainerHighest,
                                foregroundColor: colorScheme.onSurface,
                                onPressed: () =>
                                    _scrollToBottom(animated: true),
                                child: Badge(
                                  isLabelVisible: _unseenCount > 0,
                                  label: Text('$_unseenCount'),
                                  child: const Icon(
                                    Icons.arrow_downward_rounded,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Focus(
                    onKeyEvent: _handleChatInputKeyEvent,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _messageController,
                            focusNode: _messageFocusNode,
                            enabled: !isOffline,
                            maxLength: 2000,
                            minLines: 1,
                            maxLines: 5,
                            textCapitalization: TextCapitalization.sentences,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) {
                              _sendMessage();
                              _messageFocusNode.requestFocus();
                            },
                            decoration: InputDecoration(
                              hintText: l10n.typeMessage,
                              counterText: '',
                              filled: true,
                              fillColor: colorScheme.surfaceContainerHighest,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 14,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          tooltip: l10n.sendMessage,
                          onPressed:
                              !isOffline &&
                                  signaling.isInChatRoom &&
                                  signaling.isHostOnline
                              ? _sendMessage
                              : null,
                          icon: const Icon(Icons.send_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
