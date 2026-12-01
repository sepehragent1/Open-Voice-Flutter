import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../services/signaling_service.dart';

class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({
    required this.roomName,
    required this.username,
    required this.roomLink,
    required this.isHost,
    super.key,
  });

  final String roomName;
  final String username;
  final String roomLink;
  final bool isHost;

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final _messageController = TextEditingController();
  final FocusNode _messageFocusNode = FocusNode();
  late final SignalingService _signaling;
  String? _lastShownError;
  static const double _nearBottomThreshold = 120;
  final ScrollController _scrollController = ScrollController();
  bool _isNearBottom = true;
  int _unseenCount = 0;
  int _lastKnownMessageCount = 0;

  @override
  void initState() {
    super.initState();
    _signaling = context.read<SignalingService>()..addListener(_onChatUpdated);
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
    _scrollController.dispose();
    _messageController.dispose();
    _messageFocusNode.dispose();
    unawaited(_signaling.leaveChatRoom());
    super.dispose();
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
      const SnackBar(
        content: Text(
          'External link copied — share it with users outside your network.',
        ),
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
        return AlertDialog(
          title: const Text('Edit Group Info'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Group Name'),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descController,
                decoration: const InputDecoration(labelText: 'Description'),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: publicIpController,
                decoration: const InputDecoration(
                  labelText: 'Public IP (Router)',
                  hintText: 'e.g., 203.0.113.5',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                _signaling.updateChatRoomMetadata(
                  name: nameController.text,
                  description: descController.text,
                );
                try {
                  _signaling.setChatRoomPublicIp(publicIpController.text);
                } catch (error) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text('$error')));
                }
                Navigator.pop(context);
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final messages = _signaling.chatRoomMessages;
    final pendingRequests = _signaling.pendingChatJoinRequests;
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.roomName),
            Text(
              widget.roomLink,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
        actions: [
          if (_signaling.isChatRoomHost)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () => _showEditRoomDialog(context),
              tooltip: 'Edit Group Info',
            ),
          IconButton(
            tooltip: 'Copy LAN Link',
            onPressed: _copyRoomLink,
            icon: const Icon(Icons.copy_rounded),
          ),
          if (_signaling.chatRoomExternalLink != null)
            IconButton(
              tooltip: 'Copy External Link',
              onPressed: _copyExternalLink,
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
            if (widget.isHost && pendingRequests.isNotEmpty)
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
                      padding: const EdgeInsets.all(16),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final message = messages[index];
                        final isLocal = message.senderName == widget.username;
                        return Align(
                          alignment: isLocal
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: 100,
                              maxWidth: 520,
                            ),
                            child: Card(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              color: isLocal
                                  ? colorScheme.primaryContainer
                                  : colorScheme.surfaceContainerHighest,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      message.senderName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge
                                          ?.copyWith(
                                            color: colorScheme.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(message.text),
                                  ],
                                ),
                              ),
                            ),
                          ),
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
                            onPressed: () => _scrollToBottom(animated: true),
                            child: Badge(
                              isLabelVisible: _unseenCount > 0,
                              label: Text('$_unseenCount'),
                              child: const Icon(Icons.arrow_downward_rounded),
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
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      focusNode: _messageFocusNode,
                      maxLength: 2000,
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.newline,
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
                    onPressed: _signaling.isInChatRoom ? _sendMessage : null,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
