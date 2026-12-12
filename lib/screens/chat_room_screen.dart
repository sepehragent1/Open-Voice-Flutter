import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' as intl;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_localizations.dart';
import '../services/chat_room_link.dart';
import '../services/signaling_service.dart';
import 'group_info_screen.dart';

typedef HostExitChoice = ({bool keepHosting, bool remember});

class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({
    required this.roomName,
    required this.username,
    required this.roomLink,
    required this.isHost,
    this.roomDescription,
    this.isOffline = false,
    this.roomAvatar,
    this.leaveOnDispose = true,
    this.onClose,
    super.key,
  });

  static Future<HostExitChoice?> showHostExitDialog(BuildContext context) {
    var rememberChoice = false;
    final l10n = AppLocalizations.of(context)!;
    return showDialog<HostExitChoice>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.hostExitRoomPrompt),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: rememberChoice,
                onChanged: (value) =>
                    setDialogState(() => rememberChoice = value ?? false),
                title: Text(l10n.rememberHostExitChoice),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogContext)
                      .pop((keepHosting: true, remember: rememberChoice)),
              child: Text(l10n.keepHosting),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext)
                      .pop((keepHosting: false, remember: rememberChoice)),
              child: Text(l10n.closeRoom),
            ),
          ],
        ),
      ),
    );
  }

  final String roomName;
  final String username;
  final String roomLink;
  final bool isHost;
  final String? roomDescription;
  final String? roomAvatar;

  /// Host unreachable: show saved history only and disable sending.
  final bool isOffline;

  /// When false (desktop split view), leaving is managed by the parent flow.
  final bool leaveOnDispose;
  final VoidCallback? onClose;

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
  ChatMessage? _replyingToMessage;
  bool _allowPop = false;
  bool _skipLeaveOnDispose = false;
  bool _isShowingExitDialog = false;
  bool _isRecordingVoiceNote = false;
  bool _isVoiceRecordingLocked = false;
  bool _isFinishingVoiceRecording = false;
  bool _isSendingVoiceMessage = false;
  bool _cancelVoiceUploadRequested = false;
  bool _isDownloadingVoiceMessage = false;
  bool _cancelVoiceDownloadRequested = false;
  bool _isVoicePlaybackPlaying = false;
  String? _voiceRecordingPath;
  String? _loadingVoiceMessageId;
  String? _playingVoiceMessageId;
  Duration _voiceRecordingDuration = Duration.zero;
  double _voiceUploadProgress = 0;
  double _voiceDownloadProgress = 0;
  List<double> _voiceWaveformLevels = List<double>.filled(24, 0.08);
  final AudioRecorder _audioRecorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();
  StreamSubscription<Amplitude>? _amplitudeSubscription;
  StreamSubscription<PlayerState>? _playerStateSubscription;
  StreamSubscription<void>? _playerCompleteSubscription;
  Timer? _voiceRecordingTimer;
  Stopwatch? _voiceRecordingStopwatch;
  bool _cancelRecordingGesture = false;
  Offset _dragOffset = Offset.zero;
  late final AnimationController _swipeController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );

  @override
  void initState() {
    super.initState();
    _signaling = context.read<SignalingService>()..addListener(_onChatUpdated);
    _playerStateSubscription = _audioPlayer.onPlayerStateChanged.listen((
      state,
    ) {
      if (mounted) {
        setState(() => _isVoicePlaybackPlaying = state == PlayerState.playing);
      }
    });
    _playerCompleteSubscription = _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _isVoicePlaybackPlaying = false;
          _playingVoiceMessageId = null;
        });
      }
    });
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
    _voiceRecordingTimer?.cancel();
    _voiceRecordingStopwatch?.stop();
    if (_isRecordingVoiceNote) unawaited(_audioRecorder.cancel());
    _cancelVoiceUploadRequested = true;
    _cancelVoiceDownloadRequested = true;
    unawaited(_amplitudeSubscription?.cancel());
    unawaited(_playerStateSubscription?.cancel());
    unawaited(_playerCompleteSubscription?.cancel());
    unawaited(_audioRecorder.dispose());
    unawaited(_audioPlayer.dispose());
    _scrollController.dispose();
    _messageController.dispose();
    _messageFocusNode.dispose();
    if (widget.leaveOnDispose && !widget.isOffline && !_skipLeaveOnDispose) {
      unawaited(_signaling.leaveChatRoom());
    }
    super.dispose();
  }

  bool get _isCurrentlyHostingRoom =>
      _roomCode != null &&
      _signaling.isChatRoomHost &&
      _signaling.chatRoomCode == _roomCode;

  Future<void> _handleExit() async {
    if (!mounted || _isShowingExitDialog) return;
    if (_isCurrentlyHostingRoom) {
      final preference = _signaling.keepHostingPreference;
      if (preference != null) {
        await _exitChatRoom(keepHosting: preference);
        return;
      }
      _isShowingExitDialog = true;
      final choice = await ChatRoomScreen.showHostExitDialog(context);
      _isShowingExitDialog = false;
      if (!mounted || choice == null) return;
      if (choice.remember) {
        _signaling.keepHostingPreference = choice.keepHosting;
      }
      await _exitChatRoom(keepHosting: choice.keepHosting);
      return;
    }

    if (widget.onClose != null) {
      await _exitChatRoom(keepHosting: false);
      return;
    }
    await Navigator.of(context).maybePop();
  }

  Future<void> _exitChatRoom({required bool keepHosting}) async {
    if (!keepHosting && !widget.isOffline) {
      try {
        await _signaling.leaveChatRoom();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)!.requestFailed('$error'),
              ),
            ),
          );
        }
        return;
      }
    }
    _skipLeaveOnDispose = true;
    final onClose = widget.onClose;
    if (onClose != null) {
      onClose();
      return;
    }
    _allowPop = true;
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _openGroupInfo() async {
    final roomCode = _roomCode;
    final isConnectedRoom =
        !widget.isOffline &&
        roomCode != null &&
        _signaling.chatRoomCode == roomCode &&
        _signaling.isHostOnline;
    final members = isConnectedRoom
        ? _signaling.chatRoomMembers
        : const <ChatRoomMember>[];
    await GroupInfoScreen.open(
      context: context,
      groupName: isConnectedRoom
          ? _signaling.chatRoomName ?? widget.roomName
          : widget.roomName,
      description: isConnectedRoom
          ? _signaling.chatRoomDescription ?? widget.roomDescription
          : widget.roomDescription,
      avatar: isConnectedRoom
          ? _signaling.chatRoomAvatarUrl ?? widget.roomAvatar
          : widget.roomAvatar,
      roomCode: roomCode,
      roomLink: widget.roomLink,
      isHost: widget.isHost,
      members: members.isNotEmpty
          ? members
          : [
              ChatRoomMember(
                name: widget.username.trim().isEmpty
                    ? AppLocalizations.of(context)!.unknownMember
                    : widget.username,
                isHost: widget.isHost,
              ),
            ],
    );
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
      await _signaling.sendChatText(text, replyTo: _replyingToMessage);
      _messageController.clear();
      if (mounted) setState(() => _replyingToMessage = null);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.couldNotSendChatMessage('$error'))),
      );
    }
  }

  Future<void> _showAttachmentOptions() async {
    final l10n = AppLocalizations.of(context)!;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: Text(l10n.imageAttachment),
              onTap: () => Navigator.pop(sheetContext),
            ),
            ListTile(
              leading: const Icon(Icons.movie_outlined),
              title: Text(l10n.videoAttachment),
              onTap: () => Navigator.pop(sheetContext),
            ),
            ListTile(
              leading: const Icon(Icons.audiotrack_outlined),
              title: Text(l10n.audioFileAttachment),
              onTap: () => Navigator.pop(sheetContext),
            ),
            ListTile(
              leading: const Icon(Icons.insert_drive_file_outlined),
              title: Text(l10n.documentAttachment),
              onTap: () => Navigator.pop(sheetContext),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _startVoiceRecording() async {
    if (_isRecordingVoiceNote ||
        _isSendingVoiceMessage ||
        widget.isOffline ||
        !_signaling.isInChatRoom ||
        !_signaling.isHostOnline) {
      return;
    }

    final l10n = AppLocalizations.of(context)!;
    String? recordingPath;
    try {
      final hasPermission = await _audioRecorder.hasPermission();
      if (!mounted) return;
      if (!hasPermission) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.microphonePermissionDenied)),
        );
        return;
      }
      final supportsAac = await _audioRecorder.isEncoderSupported(
        AudioEncoder.aacLc,
      );
      if (!mounted) return;
      if (!supportsAac) {
        throw StateError(
          'AAC audio recording is not supported on this device.',
        );
      }
      final directory = await getTemporaryDirectory();
      recordingPath =
          '${directory.path}${Platform.pathSeparator}'
          'voice_${const Uuid().v4()}.m4a';
      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 32000,
          sampleRate: 24000,
          numChannels: 1,
        ),
        path: recordingPath,
      );
      if (!mounted) {
        await _audioRecorder.cancel();
        return;
      }

      _voiceRecordingPath = recordingPath;
      _voiceRecordingStopwatch = Stopwatch()..start();
      setState(() {
        _isRecordingVoiceNote = true;
        _isVoiceRecordingLocked = false;
        _voiceRecordingDuration = Duration.zero;
        _voiceWaveformLevels = List<double>.filled(24, 0.08);
      });
      _amplitudeSubscription = _audioRecorder
          .onAmplitudeChanged(const Duration(milliseconds: 100))
          .listen(
            (amplitude) {
              if (!mounted) return;
              final level = ((amplitude.current + 60) / 60)
                  .clamp(0.0, 1.0)
                  .toDouble();
              setState(() {
                _voiceRecordingDuration =
                    _voiceRecordingStopwatch?.elapsed ?? Duration.zero;
                _voiceWaveformLevels = [..._voiceWaveformLevels.skip(1), level];
              });
            },
            onError: (Object error, StackTrace stackTrace) {
              _showVoiceMessageError('$error');
              unawaited(_cancelVoiceRecording());
            },
          );
      _voiceRecordingTimer?.cancel();
      _voiceRecordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        final elapsed = _voiceRecordingStopwatch?.elapsed ?? Duration.zero;
        if (elapsed.inMilliseconds >= SignalingService.maxChatVoiceDurationMs) {
          unawaited(_finishVoiceRecording());
          return;
        }
        if (mounted) setState(() => _voiceRecordingDuration = elapsed);
      });
    } catch (error) {
      if (recordingPath != null) {
        try {
          await File(recordingPath).delete();
        } on FileSystemException {
          // Recording may not have created its output file.
        }
      }
      _showVoiceMessageError('$error');
    }
  }

  Future<void> _finishVoiceRecording() async {
    if (!_isRecordingVoiceNote || _isFinishingVoiceRecording) return;
    _isFinishingVoiceRecording = true;
    _voiceRecordingTimer?.cancel();
    _voiceRecordingStopwatch?.stop();
    final duration = _voiceRecordingStopwatch?.elapsed ?? Duration.zero;
    try {
      await _amplitudeSubscription?.cancel();
      _amplitudeSubscription = null;
      final path = await _audioRecorder.stop() ?? _voiceRecordingPath;
      _voiceRecordingPath = null;
      if (mounted) {
        setState(() {
          _isRecordingVoiceNote = false;
          _isVoiceRecordingLocked = false;
        });
      }
      if (path == null || duration < const Duration(milliseconds: 300)) {
        if (path != null) {
          try {
            await File(path).delete();
          } on FileSystemException {
            // The recorder may already have removed the file.
          }
        }
        return;
      }
      await _sendRecordedVoice(File(path), duration);
    } catch (error) {
      _showVoiceMessageError('$error');
      if (mounted) {
        setState(() {
          _isRecordingVoiceNote = false;
          _isVoiceRecordingLocked = false;
        });
      }
    } finally {
      _voiceRecordingStopwatch = null;
      _isFinishingVoiceRecording = false;
    }
  }

  Future<void> _cancelVoiceRecording() async {
    if (_isSendingVoiceMessage) {
      setState(() => _cancelVoiceUploadRequested = true);
      return;
    }
    if (!_isRecordingVoiceNote || _isFinishingVoiceRecording) return;
    _isFinishingVoiceRecording = true;
    _voiceRecordingTimer?.cancel();
    _voiceRecordingStopwatch?.stop();
    final path = _voiceRecordingPath;
    _voiceRecordingPath = null;
    try {
      await _audioRecorder.cancel();
      await _amplitudeSubscription?.cancel();
      _amplitudeSubscription = null;
      if (path != null) {
        try {
          await File(path).delete();
        } on FileSystemException {
          // The recorder may already have removed the file.
        }
      }
    } catch (error) {
      _showVoiceMessageError('$error');
    } finally {
      _voiceRecordingStopwatch = null;
      _isFinishingVoiceRecording = false;
      if (mounted) {
        setState(() {
          _isRecordingVoiceNote = false;
          _isVoiceRecordingLocked = false;
          _voiceRecordingDuration = Duration.zero;
        });
      }
    }
  }

  Future<void> _sendRecordedVoice(File audioFile, Duration duration) async {
    if (!mounted) return;
    setState(() {
      _isSendingVoiceMessage = true;
      _cancelVoiceUploadRequested = false;
      _voiceUploadProgress = 0;
    });
    try {
      await _signaling.sendChatVoice(
        audioFile,
        duration: duration,
        isCancelled: () => _cancelVoiceUploadRequested,
        onProgress: (progress) {
          if (mounted) setState(() => _voiceUploadProgress = progress);
        },
      );
      _scrollToBottom(animated: true);
    } on ChatVoiceUploadCancelled {
      // The upload was cancelled by the user.
    } catch (error) {
      if (mounted) {
        _showVoiceMessageError(
          AppLocalizations.of(context)!.voiceMessageSendFailed('$error'),
        );
      }
    } finally {
      try {
        if (await audioFile.exists()) await audioFile.delete();
      } on FileSystemException {
        // The temporary recording may already have been removed.
      }
      if (mounted) {
        setState(() {
          _isSendingVoiceMessage = false;
          _voiceUploadProgress = 0;
          _cancelVoiceUploadRequested = false;
        });
      }
    }
  }

  void _handleVoiceLongPressMove(LongPressMoveUpdateDetails details) {
    if (!_isRecordingVoiceNote || _isVoiceRecordingLocked) return;
    final offset = details.offsetFromOrigin;
    if (offset.dx <= -100) {
      _cancelRecordingGesture = true;
      unawaited(_cancelVoiceRecording());
    } else if (offset.dy <= -90) {
      setState(() => _isVoiceRecordingLocked = true);
    }
  }

  void _showVoiceMessageError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatVoiceDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _toggleVoicePlayback(ChatMessage message) async {
    final voiceId = message.voiceId;
    if (voiceId == null) return;
    if (_loadingVoiceMessageId == voiceId) {
      setState(() => _cancelVoiceDownloadRequested = true);
      return;
    }
    if (_playingVoiceMessageId == voiceId) {
      if (_isVoicePlaybackPlaying) {
        await _audioPlayer.pause();
      } else {
        await _audioPlayer.resume();
      }
      return;
    }

    final roomCode = _roomCode;
    if (roomCode == null) return;
    final parsedLink = ChatRoomLink.tryParse(widget.roomLink);
    setState(() {
      _loadingVoiceMessageId = voiceId;
      _isDownloadingVoiceMessage = true;
      _cancelVoiceDownloadRequested = false;
      _voiceDownloadProgress = 0;
    });
    try {
      await _audioPlayer.stop();
      if (mounted) {
        setState(() {
          _playingVoiceMessageId = null;
          _isVoicePlaybackPlaying = false;
        });
      }
      final path = await _signaling.downloadChatVoiceMessage(
        message,
        roomCode: roomCode,
        hostIp: parsedLink?.ip,
        port: parsedLink?.port,
        isCancelled: () => _cancelVoiceDownloadRequested,
        onProgress: (progress) {
          if (mounted) setState(() => _voiceDownloadProgress = progress);
        },
      );
      if (_cancelVoiceDownloadRequested) return;
      _playingVoiceMessageId = voiceId;
      await _audioPlayer.play(DeviceFileSource(path));
    } on ChatVoiceUploadCancelled {
      // The download was cancelled by the user.
    } catch (error) {
      _showVoiceMessageError('$error');
    } finally {
      if (mounted) {
        setState(() {
          _loadingVoiceMessageId = null;
          _isDownloadingVoiceMessage = false;
          _voiceDownloadProgress = 0;
          _cancelVoiceDownloadRequested = false;
        });
      }
    }
  }

  Widget _buildVoiceMessageContent(ChatMessage message, bool isLocal) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final voiceId = message.voiceId!;
    final isLoading =
        _isDownloadingVoiceMessage && _loadingVoiceMessageId == voiceId;
    final isPlaying =
        _playingVoiceMessageId == voiceId && _isVoicePlaybackPlaying;
    final duration = Duration(milliseconds: message.voiceDurationMs ?? 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!isLocal) ...[
          Text(
            message.senderName,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
        ],
        if (message.repliedToMessageId != null) ...[
          Text(
            '@${message.repliedToSenderName ?? ''}: '
            '${message.repliedToText ?? ''}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
        ],
        Row(
          children: [
            if (isLoading)
              SizedBox(
                width: 44,
                height: 44,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: _voiceDownloadProgress > 0
                          ? _voiceDownloadProgress
                          : null,
                      strokeWidth: 2,
                    ),
                    IconButton(
                      tooltip: l10n.cancelVoiceUpload,
                      onPressed: () =>
                          setState(() => _cancelVoiceDownloadRequested = true),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
              )
            else
              IconButton(
                tooltip: isPlaying
                    ? l10n.pauseVoiceMessage
                    : l10n.playVoiceMessage,
                onPressed: () => _toggleVoicePlayback(message),
                icon: Icon(
                  isPlaying
                      ? Icons.pause_circle_filled
                      : Icons.play_circle_fill,
                  size: 34,
                ),
              ),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  for (var index = 0; index < 18; index++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      width: 3,
                      height: 7 + ((index * 11) % 18).toDouble(),
                      decoration: BoxDecoration(
                        color: isPlaying
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              _formatVoiceDuration(duration),
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ],
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Text(
            _formatTehranTime(message.timestamp),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRecordingWaveform(ColorScheme colorScheme) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      key: const ValueKey<String>('voice-recording'),
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: const BoxDecoration(
              color: Colors.red,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      l10n.recordingVoiceNote,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Colors.red,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatVoiceDuration(_voiceRecordingDuration),
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                SizedBox(
                  height: 20,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      for (final level in _voiceWaveformLevels)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 100),
                          width: 3,
                          height: 4 + level * 16,
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVoiceUploadProgress(ColorScheme colorScheme) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      key: const ValueKey<String>('voice-uploading'),
      height: 64,
      padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.voiceMessage,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: _voiceUploadProgress > 0 ? _voiceUploadProgress : null,
                  strokeWidth: 2,
                ),
                IconButton(
                  tooltip: l10n.cancelVoiceUpload,
                  onPressed: () =>
                      setState(() => _cancelVoiceUploadRequested = true),
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
          ),
        ],
      ),
    );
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

  /// Shows Iran Standard Time (UTC+3:30) in the locale's preferred format.
  String _formatTehranTime(DateTime timestamp) {
    final tehranTime = timestamp.toUtc().add(_tehranOffset);
    return intl.DateFormat.jm().format(tehranTime);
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
          value: 'reply',
          child: Text(AppLocalizations.of(context)!.reply),
        ),
        PopupMenuItem(
          value: 'copy',
          child: Text(AppLocalizations.of(context)!.copyText),
        ),
      ],
    );
    if (action == 'reply') {
      _setReplyingTo(message);
    } else if (action == 'copy') {
      await _copyMessageText(message.text);
    }
  }

  Future<void> _showMobileMessageMenu(ChatMessage message) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.reply_rounded),
              title: Text(AppLocalizations.of(context)!.reply),
              onTap: () => Navigator.of(sheetContext).pop('reply'),
            ),
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: Text(AppLocalizations.of(context)!.copyText),
              onTap: () => Navigator.of(sheetContext).pop('copy'),
            ),
          ],
        ),
      ),
    );
    if (action == 'reply') {
      _setReplyingTo(message);
    } else if (action == 'copy') {
      await _copyMessageText(message.text);
    }
  }

  void _setReplyingTo(ChatMessage message) {
    setState(() => _replyingToMessage = message);
    _messageFocusNode.requestFocus();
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

  @override
  Widget build(BuildContext context) {
    final signaling = context.watch<SignalingService>();
    final roomCode = ChatRoomLink.tryParse(widget.roomLink)?.code;
    final isCurrentRoom =
        roomCode != null && signaling.chatRoomCode == roomCode;
    final isKicked =
        roomCode != null && signaling.isChatRoomKickedFor(roomCode);
    final isOffline =
        widget.isOffline ||
        isKicked ||
        !isCurrentRoom ||
        !signaling.isHostOnline;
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
    final screen = GestureDetector(
      onHorizontalDragUpdate: widget.leaveOnDispose
          ? _handleSwipeDragUpdate
          : null,
      onHorizontalDragEnd: widget.leaveOnDispose ? _handleSwipeDragEnd : null,
      child: Transform.translate(
        offset: _dragOffset,
        child: Scaffold(
          appBar: AppBar(
            leading: widget.leaveOnDispose ? const BackButton() : null,
            backgroundColor: colorScheme.surface,
            scrolledUnderElevation: 0,
            title: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => unawaited(_openGroupInfo()),
              child: Column(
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
            ),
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
                                      onDoubleTap: isDesktop
                                          ? () => _setReplyingTo(message)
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
                                              border:
                                                  message.repliedToUserId ==
                                                      _signaling.userId
                                                  ? Border.all(
                                                      color: Colors.amber
                                                          .withValues(
                                                            alpha: 0.5,
                                                          ),
                                                      width: 2,
                                                    )
                                                  : null,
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
                                              child:
                                                  message.messageType ==
                                                      ChatMessageType.voice
                                                  ? _buildVoiceMessageContent(
                                                      message,
                                                      isLocal,
                                                    )
                                                  : Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .stretch,
                                                      children: [
                                                        if (!isLocal) ...[
                                                          Text(
                                                            message.senderName,
                                                            style:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .textTheme
                                                                    .labelLarge
                                                                    ?.copyWith(
                                                                      color: colorScheme
                                                                          .primary,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w700,
                                                                    ),
                                                          ),
                                                          const SizedBox(
                                                            height: 4,
                                                          ),
                                                        ],
                                                        if (message
                                                                .repliedToMessageId !=
                                                            null) ...[
                                                          Container(
                                                            padding:
                                                                const EdgeInsets.all(
                                                                  8,
                                                                ),
                                                            decoration: BoxDecoration(
                                                              color: colorScheme
                                                                  .surface
                                                                  .withValues(
                                                                    alpha: 0.55,
                                                                  ),
                                                              border: const BorderDirectional(
                                                                start: BorderSide(
                                                                  color: Colors
                                                                      .amber,
                                                                  width: 3,
                                                                ),
                                                              ),
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    8,
                                                                  ),
                                                            ),
                                                            child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .stretch,
                                                              children: [
                                                                Text(
                                                                  '@${message.repliedToSenderName ?? ''}',
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                                                    color: colorScheme
                                                                        .primary,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                  ),
                                                                ),
                                                                Text(
                                                                  message.repliedToText ??
                                                                      '',
                                                                  maxLines: 2,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: Theme.of(
                                                                    context,
                                                                  ).textTheme.bodySmall,
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            height: 8,
                                                          ),
                                                        ],
                                                        if (isDesktop)
                                                          SelectionArea(
                                                            child: messageText,
                                                          )
                                                        else
                                                          messageText,
                                                        const SizedBox(
                                                          height: 4,
                                                        ),
                                                        Align(
                                                          alignment:
                                                              AlignmentDirectional
                                                                  .centerEnd,
                                                          child: Text(
                                                            _formatTehranTime(
                                                              message.timestamp,
                                                            ),
                                                            style:
                                                                Theme.of(
                                                                  context,
                                                                ).textTheme.labelSmall?.copyWith(
                                                                  fontSize: 13,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w500,
                                                                  color: colorScheme
                                                                      .onSurface,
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
                  child: isKicked
                      ? Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            l10n.noGroupAccess,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: colorScheme.onSurface),
                          ),
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_replyingToMessage != null)
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsetsDirectional.only(
                                  start: 12,
                                  end: 4,
                                  top: 6,
                                  bottom: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.surfaceContainerHighest,
                                  border: const BorderDirectional(
                                    start: BorderSide(
                                      color: Colors.amber,
                                      width: 3,
                                    ),
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${l10n.reply} · '
                                            '@${_replyingToMessage!.senderName}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelMedium
                                                ?.copyWith(
                                                  color: colorScheme.primary,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          Text(
                                            _replyingToMessage!.text,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: l10n.cancel,
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => setState(
                                        () => _replyingToMessage = null,
                                      ),
                                      icon: const Icon(Icons.close, size: 18),
                                    ),
                                  ],
                                ),
                              ),
                            Focus(
                              onKeyEvent: _handleChatInputKeyEvent,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color:
                                          colorScheme.surfaceContainerHighest,
                                      shape: BoxShape.circle,
                                    ),
                                    child: IconButton(
                                      tooltip: l10n.attachFile,
                                      onPressed: _showAttachmentOptions,
                                      icon: const Icon(Icons.attach_file),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: AnimatedSwitcher(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      child: _isSendingVoiceMessage
                                          ? _buildVoiceUploadProgress(
                                              colorScheme,
                                            )
                                          : _isRecordingVoiceNote
                                          ? _buildRecordingWaveform(colorScheme)
                                          : TextField(
                                              key: const ValueKey<String>(
                                                'message-input',
                                              ),
                                              controller: _messageController,
                                              focusNode: _messageFocusNode,
                                              enabled: !isOffline,
                                              maxLength: 2000,
                                              minLines: 1,
                                              maxLines: 5,
                                              textCapitalization:
                                                  TextCapitalization.sentences,
                                              textInputAction:
                                                  TextInputAction.send,
                                              onSubmitted: (_) {
                                                _sendMessage();
                                                _messageFocusNode
                                                    .requestFocus();
                                              },
                                              decoration: InputDecoration(
                                                hintText: l10n.typeMessage,
                                                counterText: '',
                                                filled: true,
                                                fillColor: colorScheme
                                                    .surfaceContainerHighest,
                                                contentPadding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 20,
                                                      vertical: 14,
                                                    ),
                                                border: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(24),
                                                  borderSide: BorderSide.none,
                                                ),
                                              ),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  if (_isRecordingVoiceNote) ...[
                                    IconButton(
                                      tooltip: l10n.cancelVoiceRecording,
                                      onPressed: _cancelVoiceRecording,
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                                    IconButton(
                                      tooltip: l10n.lockVoiceRecording,
                                      onPressed: () => setState(
                                        () => _isVoiceRecordingLocked =
                                            !_isVoiceRecordingLocked,
                                      ),
                                      icon: Icon(
                                        _isVoiceRecordingLocked
                                            ? Icons.lock_rounded
                                            : Icons.lock_open_rounded,
                                      ),
                                    ),
                                    IconButton.filled(
                                      tooltip: l10n.sendVoiceMessage,
                                      onPressed: _finishVoiceRecording,
                                      icon: const Icon(Icons.send_rounded),
                                    ),
                                  ] else if (!_isSendingVoiceMessage)
                                    ValueListenableBuilder<TextEditingValue>(
                                      valueListenable: _messageController,
                                      builder: (context, value, _) {
                                        final hasText = value.text
                                            .trim()
                                            .isNotEmpty;
                                        final icon = hasText
                                            ? Icons.send_rounded
                                            : Icons.mic;
                                        return GestureDetector(
                                          onLongPressStart: hasText
                                              ? null
                                              : (_) {
                                                  _cancelRecordingGesture =
                                                      false;
                                                  unawaited(
                                                    _startVoiceRecording(),
                                                  );
                                                },
                                          onLongPressMoveUpdate:
                                              _handleVoiceLongPressMove,
                                          onLongPressEnd: (_) {
                                            if (_cancelRecordingGesture) {
                                              _cancelRecordingGesture = false;
                                              return;
                                            }
                                            if (_isRecordingVoiceNote &&
                                                !_isVoiceRecordingLocked) {
                                              unawaited(
                                                _finishVoiceRecording(),
                                              );
                                            }
                                          },
                                          onLongPressCancel: () {
                                            if (_isRecordingVoiceNote &&
                                                !_isVoiceRecordingLocked) {
                                              unawaited(
                                                _cancelVoiceRecording(),
                                              );
                                            }
                                          },
                                          child: IconButton.filled(
                                            tooltip: hasText
                                                ? l10n.sendMessage
                                                : l10n.recordVoiceMessage,
                                            onPressed: () {
                                              if (hasText) {
                                                unawaited(_sendMessage());
                                              } else {
                                                unawaited(
                                                  _startVoiceRecording(),
                                                );
                                              }
                                            },
                                            icon: AnimatedSwitcher(
                                              duration: const Duration(
                                                milliseconds: 180,
                                              ),
                                              child: Icon(
                                                icon,
                                                key: ValueKey<IconData>(icon),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_isCurrentlyHostingRoom || widget.onClose != null) {
            unawaited(_handleExit());
          } else {
            unawaited(Navigator.of(context).maybePop());
          }
        },
      },
      child: PopScope<void>(
        canPop: !_isCurrentlyHostingRoom || _allowPop,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_handleExit());
        },
        child: screen,
      ),
    );
  }
}
