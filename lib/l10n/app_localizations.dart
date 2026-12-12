import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fa.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fa'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Open Voice'**
  String get appTitle;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @persian.
  ///
  /// In en, this message translates to:
  /// **'Persian (فارسی)'**
  String get persian;

  /// No description provided for @systemDefault.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get systemDefault;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @settingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose your preferred language and appearance.'**
  String get settingsSubtitle;

  /// No description provided for @storage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storage;

  /// No description provided for @storageLocation.
  ///
  /// In en, this message translates to:
  /// **'Storage location'**
  String get storageLocation;

  /// No description provided for @defaultDocuments.
  ///
  /// In en, this message translates to:
  /// **'Default (Documents)'**
  String get defaultDocuments;

  /// No description provided for @chooseStorageLocation.
  ///
  /// In en, this message translates to:
  /// **'Choose a storage folder'**
  String get chooseStorageLocation;

  /// No description provided for @attachFile.
  ///
  /// In en, this message translates to:
  /// **'Attach a file'**
  String get attachFile;

  /// No description provided for @imageAttachment.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get imageAttachment;

  /// No description provided for @videoAttachment.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get videoAttachment;

  /// No description provided for @audioFileAttachment.
  ///
  /// In en, this message translates to:
  /// **'Audio File'**
  String get audioFileAttachment;

  /// No description provided for @documentAttachment.
  ///
  /// In en, this message translates to:
  /// **'Document/File'**
  String get documentAttachment;

  /// No description provided for @settingsSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save settings: {error}'**
  String settingsSaveError(String error);

  /// No description provided for @requestFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not complete the request: {error}'**
  String requestFailed(String error);

  /// No description provided for @connectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Connection failed: Room not found or invalid IP.'**
  String get connectionFailed;

  /// No description provided for @hostingFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start the room server: {error}'**
  String hostingFailed(String error);

  /// No description provided for @microphoneFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not access the microphone: {error}'**
  String microphoneFailed(String error);

  /// No description provided for @microphoneUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Microphone not found or access denied'**
  String get microphoneUnavailable;

  /// No description provided for @noLocalAddress.
  ///
  /// In en, this message translates to:
  /// **'No local IPv4 address is available. Connect to a network and try again.'**
  String get noLocalAddress;

  /// No description provided for @homeTagline.
  ///
  /// In en, this message translates to:
  /// **'Voice, directly.'**
  String get homeTagline;

  /// No description provided for @welcomeUser.
  ///
  /// In en, this message translates to:
  /// **'Welcome, {name}.'**
  String welcomeUser(String name);

  /// No description provided for @homeDescription.
  ///
  /// In en, this message translates to:
  /// **'Host a room or join one using its network address.'**
  String get homeDescription;

  /// No description provided for @voice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get voice;

  /// No description provided for @chat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chat;

  /// No description provided for @roomSettings.
  ///
  /// In en, this message translates to:
  /// **'Room settings'**
  String get roomSettings;

  /// No description provided for @roomName.
  ///
  /// In en, this message translates to:
  /// **'Room name'**
  String get roomName;

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// No description provided for @yourDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Your Display Name'**
  String get yourDisplayName;

  /// No description provided for @chatHistory.
  ///
  /// In en, this message translates to:
  /// **'Room history'**
  String get chatHistory;

  /// No description provided for @noChatRoomHistory.
  ///
  /// In en, this message translates to:
  /// **'No chat rooms yet. Host or join one to see it here.'**
  String get noChatRoomHistory;

  /// No description provided for @hostedRoom.
  ///
  /// In en, this message translates to:
  /// **'Hosted'**
  String get hostedRoom;

  /// No description provided for @joinedRoom.
  ///
  /// In en, this message translates to:
  /// **'Joined'**
  String get joinedRoom;

  /// No description provided for @sampleChatRoomOne.
  ///
  /// In en, this message translates to:
  /// **'Design Team'**
  String get sampleChatRoomOne;

  /// No description provided for @sampleChatRoomTwo.
  ///
  /// In en, this message translates to:
  /// **'Friends Room'**
  String get sampleChatRoomTwo;

  /// No description provided for @sampleChatRoomThree.
  ///
  /// In en, this message translates to:
  /// **'Weekly Chat'**
  String get sampleChatRoomThree;

  /// No description provided for @hostNewChatRoom.
  ///
  /// In en, this message translates to:
  /// **'Host New Chat Room'**
  String get hostNewChatRoom;

  /// No description provided for @joinChatRoom.
  ///
  /// In en, this message translates to:
  /// **'Join Chat Room'**
  String get joinChatRoom;

  /// No description provided for @roomLink.
  ///
  /// In en, this message translates to:
  /// **'Room Link'**
  String get roomLink;

  /// No description provided for @roomLinkHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 192.168.1.10:A7B9X2'**
  String get roomLinkHint;

  /// No description provided for @invalidRoomLink.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid Room Link in the format IP:ROOM_CODE.'**
  String get invalidRoomLink;

  /// No description provided for @invalidRoomCode.
  ///
  /// In en, this message translates to:
  /// **'The room code must be 6 letters or numbers.'**
  String get invalidRoomCode;

  /// No description provided for @chatRoomApprovalPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the host to approve your request...'**
  String get chatRoomApprovalPending;

  /// No description provided for @copyRoomLink.
  ///
  /// In en, this message translates to:
  /// **'Copy room link'**
  String get copyRoomLink;

  /// No description provided for @roomLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Room link copied'**
  String get roomLinkCopied;

  /// No description provided for @chatRoomDefault.
  ///
  /// In en, this message translates to:
  /// **'Chat Room'**
  String get chatRoomDefault;

  /// No description provided for @hostIp.
  ///
  /// In en, this message translates to:
  /// **'Host IP'**
  String get hostIp;

  /// No description provided for @hostIpHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 192.168.1.10'**
  String get hostIpHint;

  /// No description provided for @port.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get port;

  /// No description provided for @turnConfigs.
  ///
  /// In en, this message translates to:
  /// **'TURN Configs'**
  String get turnConfigs;

  /// No description provided for @noTurnConfigs.
  ///
  /// In en, this message translates to:
  /// **'No configurations yet. STUN will be used by default.'**
  String get noTurnConfigs;

  /// No description provided for @addTurnConfig.
  ///
  /// In en, this message translates to:
  /// **'Add TURN Config'**
  String get addTurnConfig;

  /// No description provided for @deleteSelectedTurnConfig.
  ///
  /// In en, this message translates to:
  /// **'Delete config'**
  String get deleteSelectedTurnConfig;

  /// No description provided for @showMore.
  ///
  /// In en, this message translates to:
  /// **'Show More'**
  String get showMore;

  /// No description provided for @showLess.
  ///
  /// In en, this message translates to:
  /// **'Show Less'**
  String get showLess;

  /// No description provided for @hostRoom.
  ///
  /// In en, this message translates to:
  /// **'Host a Room'**
  String get hostRoom;

  /// No description provided for @joinRoom.
  ///
  /// In en, this message translates to:
  /// **'Join a Room'**
  String get joinRoom;

  /// No description provided for @starting.
  ///
  /// In en, this message translates to:
  /// **'Starting...'**
  String get starting;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @enterValidPort.
  ///
  /// In en, this message translates to:
  /// **'Enter a port between 1 and 65535.'**
  String get enterValidPort;

  /// No description provided for @enterValidIpv4.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid IPv4 address, such as 192.168.1.10.'**
  String get enterValidIpv4;

  /// No description provided for @joinRejected.
  ///
  /// In en, this message translates to:
  /// **'Your request to join was rejected by the host.'**
  String get joinRejected;

  /// No description provided for @systemNotificationJoinRequestTitle.
  ///
  /// In en, this message translates to:
  /// **'New join request'**
  String get systemNotificationJoinRequestTitle;

  /// No description provided for @systemNotificationJoinRequestBody.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to join your room.'**
  String systemNotificationJoinRequestBody(String name);

  /// No description provided for @systemNotificationJoinAcceptedTitle.
  ///
  /// In en, this message translates to:
  /// **'Join request accepted'**
  String get systemNotificationJoinAcceptedTitle;

  /// No description provided for @systemNotificationJoinAcceptedBody.
  ///
  /// In en, this message translates to:
  /// **'You joined {room}.'**
  String systemNotificationJoinAcceptedBody(String room);

  /// No description provided for @systemNotificationJoinRejectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Join request rejected'**
  String get systemNotificationJoinRejectedTitle;

  /// No description provided for @systemNotificationJoinRejectedBody.
  ///
  /// In en, this message translates to:
  /// **'Your request to join was rejected.'**
  String get systemNotificationJoinRejectedBody;

  /// No description provided for @couldNotLoadName.
  ///
  /// In en, this message translates to:
  /// **'Could not load your saved name: {error}'**
  String couldNotLoadName(String error);

  /// No description provided for @couldNotLoadTurnConfigs.
  ///
  /// In en, this message translates to:
  /// **'Could not load TURN configurations: {error}'**
  String couldNotLoadTurnConfigs(String error);

  /// No description provided for @couldNotSaveName.
  ///
  /// In en, this message translates to:
  /// **'Could not save your name: {error}'**
  String couldNotSaveName(String error);

  /// No description provided for @couldNotSaveTurnConfig.
  ///
  /// In en, this message translates to:
  /// **'Could not save TURN configuration: {error}'**
  String couldNotSaveTurnConfig(String error);

  /// No description provided for @couldNotSelectTurnConfig.
  ///
  /// In en, this message translates to:
  /// **'Could not select TURN configuration: {error}'**
  String couldNotSelectTurnConfig(String error);

  /// No description provided for @deleteTurnConfigTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete TURN Config?'**
  String get deleteTurnConfigTitle;

  /// No description provided for @deleteTurnConfigConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? This cannot be undone.'**
  String deleteTurnConfigConfirm(String name);

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @profileNamePrompt.
  ///
  /// In en, this message translates to:
  /// **'What\'s your name?'**
  String get profileNamePrompt;

  /// No description provided for @displayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get displayName;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @nameLengthError.
  ///
  /// In en, this message translates to:
  /// **'Enter a name of 1 to 40 characters.'**
  String get nameLengthError;

  /// No description provided for @nameSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save your name: {error}'**
  String nameSaveError(String error);

  /// No description provided for @turnConfigAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add TURN Config'**
  String get turnConfigAddTitle;

  /// No description provided for @turnConfigEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit TURN Config'**
  String get turnConfigEditTitle;

  /// No description provided for @configName.
  ///
  /// In en, this message translates to:
  /// **'Config Name'**
  String get configName;

  /// No description provided for @configNameHint.
  ///
  /// In en, this message translates to:
  /// **'My Home Server'**
  String get configNameHint;

  /// No description provided for @turnUrl.
  ///
  /// In en, this message translates to:
  /// **'TURN URL'**
  String get turnUrl;

  /// No description provided for @turnUrlHint.
  ///
  /// In en, this message translates to:
  /// **'turn:1.2.3.4:5349'**
  String get turnUrlHint;

  /// No description provided for @turnUsername.
  ///
  /// In en, this message translates to:
  /// **'TURN Username'**
  String get turnUsername;

  /// No description provided for @turnPassword.
  ///
  /// In en, this message translates to:
  /// **'TURN Password'**
  String get turnPassword;

  /// No description provided for @turnConfigValidation.
  ///
  /// In en, this message translates to:
  /// **'Complete all fields with a valid TURN URL and port.'**
  String get turnConfigValidation;

  /// No description provided for @waitingApproval.
  ///
  /// In en, this message translates to:
  /// **'Waiting for host approval...'**
  String get waitingApproval;

  /// No description provided for @cancelRequest.
  ///
  /// In en, this message translates to:
  /// **'Cancel Request'**
  String get cancelRequest;

  /// No description provided for @cancelRequestError.
  ///
  /// In en, this message translates to:
  /// **'Could not cancel the join request: {error}'**
  String cancelRequestError(String error);

  /// No description provided for @hostingOn.
  ///
  /// In en, this message translates to:
  /// **'Hosting on {ip}:{port}'**
  String hostingOn(String ip, String port);

  /// No description provided for @roomAt.
  ///
  /// In en, this message translates to:
  /// **'Room: {ip}:{port}'**
  String roomAt(String ip, String port);

  /// No description provided for @youAreHosting.
  ///
  /// In en, this message translates to:
  /// **'You are hosting'**
  String get youAreHosting;

  /// No description provided for @connected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get connected;

  /// No description provided for @connectionIssue.
  ///
  /// In en, this message translates to:
  /// **'Connection issue'**
  String get connectionIssue;

  /// No description provided for @connectionLostReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Connection lost. Reconnecting...'**
  String get connectionLostReconnecting;

  /// No description provided for @reconnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reconnect. You have left the room.'**
  String get reconnectFailed;

  /// No description provided for @qualityStrong.
  ///
  /// In en, this message translates to:
  /// **'Strong'**
  String get qualityStrong;

  /// No description provided for @qualityMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get qualityMedium;

  /// No description provided for @qualityWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak'**
  String get qualityWeak;

  /// No description provided for @shareRoom.
  ///
  /// In en, this message translates to:
  /// **'Share {ip}:{port} with others.'**
  String shareRoom(String ip, String port);

  /// No description provided for @youJoined.
  ///
  /// In en, this message translates to:
  /// **'You joined {ip}:{port}.'**
  String youJoined(String ip, String port);

  /// No description provided for @peopleInRoom.
  ///
  /// In en, this message translates to:
  /// **'People in this room'**
  String get peopleInRoom;

  /// No description provided for @waitingMembers.
  ///
  /// In en, this message translates to:
  /// **'Waiting for room members'**
  String get waitingMembers;

  /// No description provided for @moderator.
  ///
  /// In en, this message translates to:
  /// **'Moderator'**
  String get moderator;

  /// No description provided for @inRoom.
  ///
  /// In en, this message translates to:
  /// **'In the room'**
  String get inRoom;

  /// No description provided for @peerVolume.
  ///
  /// In en, this message translates to:
  /// **'Peer volume'**
  String get peerVolume;

  /// No description provided for @audioDevices.
  ///
  /// In en, this message translates to:
  /// **'Audio devices'**
  String get audioDevices;

  /// No description provided for @inputMicrophone.
  ///
  /// In en, this message translates to:
  /// **'Input (Microphone)'**
  String get inputMicrophone;

  /// No description provided for @outputSpeaker.
  ///
  /// In en, this message translates to:
  /// **'Output (Speaker)'**
  String get outputSpeaker;

  /// No description provided for @defaultDeviceSuffix.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get defaultDeviceSuffix;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh device list'**
  String get refresh;

  /// No description provided for @noAudioDevices.
  ///
  /// In en, this message translates to:
  /// **'No audio devices found.'**
  String get noAudioDevices;

  /// No description provided for @disconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get disconnected;

  /// No description provided for @kickPeerTooltip.
  ///
  /// In en, this message translates to:
  /// **'Kick {name}'**
  String kickPeerTooltip(String name);

  /// No description provided for @wantsToJoin.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to join'**
  String wantsToJoin(String name);

  /// No description provided for @reject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get reject;

  /// No description provided for @approve.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approve;

  /// No description provided for @mute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get mute;

  /// No description provided for @unmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get unmute;

  /// No description provided for @leaveRoom.
  ///
  /// In en, this message translates to:
  /// **'Leave Room'**
  String get leaveRoom;

  /// No description provided for @hostExitRoomPrompt.
  ///
  /// In en, this message translates to:
  /// **'Do you want to keep hosting this room in the background, or close it completely?'**
  String get hostExitRoomPrompt;

  /// No description provided for @rememberHostExitChoice.
  ///
  /// In en, this message translates to:
  /// **'Remember my choice for this session'**
  String get rememberHostExitChoice;

  /// No description provided for @keepHosting.
  ///
  /// In en, this message translates to:
  /// **'Keep Hosting'**
  String get keepHosting;

  /// No description provided for @closeRoom.
  ///
  /// In en, this message translates to:
  /// **'Close Room'**
  String get closeRoom;

  /// No description provided for @confirmLeaveRoomTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave room?'**
  String get confirmLeaveRoomTitle;

  /// No description provided for @confirmLeaveRoomMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to leave the room?'**
  String get confirmLeaveRoomMessage;

  /// No description provided for @roomClosed.
  ///
  /// In en, this message translates to:
  /// **'The host has closed the room.'**
  String get roomClosed;

  /// No description provided for @kickedFromRoom.
  ///
  /// In en, this message translates to:
  /// **'You have been kicked from the room by the host.'**
  String get kickedFromRoom;

  /// No description provided for @couldNotChangeMic.
  ///
  /// In en, this message translates to:
  /// **'Could not change microphone state: {error}'**
  String couldNotChangeMic(String error);

  /// No description provided for @couldNotLeaveRoom.
  ///
  /// In en, this message translates to:
  /// **'Could not leave the room cleanly: {error}'**
  String couldNotLeaveRoom(String error);

  /// No description provided for @couldNotApprove.
  ///
  /// In en, this message translates to:
  /// **'Could not approve join request: {error}'**
  String couldNotApprove(String error);

  /// No description provided for @couldNotReject.
  ///
  /// In en, this message translates to:
  /// **'Could not reject join request: {error}'**
  String couldNotReject(String error);

  /// No description provided for @kickTitle.
  ///
  /// In en, this message translates to:
  /// **'Kick {name}?'**
  String kickTitle(String name);

  /// No description provided for @kickConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to remove {name} from this room?'**
  String kickConfirm(String name);

  /// No description provided for @kick.
  ///
  /// In en, this message translates to:
  /// **'Kick'**
  String get kick;

  /// No description provided for @couldNotKick.
  ///
  /// In en, this message translates to:
  /// **'Could not kick {name}: {error}'**
  String couldNotKick(String name, String error);

  /// No description provided for @couldNotReleaseResources.
  ///
  /// In en, this message translates to:
  /// **'Could not release room resources: {error}'**
  String couldNotReleaseResources(String error);

  /// No description provided for @roomChat.
  ///
  /// In en, this message translates to:
  /// **'Room chat'**
  String get roomChat;

  /// No description provided for @youWereMentioned.
  ///
  /// In en, this message translates to:
  /// **'You were mentioned'**
  String get youWereMentioned;

  /// No description provided for @closeChat.
  ///
  /// In en, this message translates to:
  /// **'Close chat'**
  String get closeChat;

  /// No description provided for @noChatMessages.
  ///
  /// In en, this message translates to:
  /// **'No messages yet. Say hello!'**
  String get noChatMessages;

  /// No description provided for @typeMessage.
  ///
  /// In en, this message translates to:
  /// **'Type a message'**
  String get typeMessage;

  /// No description provided for @sendMessage.
  ///
  /// In en, this message translates to:
  /// **'Send message'**
  String get sendMessage;

  /// No description provided for @addEmoji.
  ///
  /// In en, this message translates to:
  /// **'Add emoji'**
  String get addEmoji;

  /// No description provided for @couldNotSendChatMessage.
  ///
  /// In en, this message translates to:
  /// **'Could not send chat message: {error}'**
  String couldNotSendChatMessage(String error);

  /// No description provided for @chatsTab.
  ///
  /// In en, this message translates to:
  /// **'Chats'**
  String get chatsTab;

  /// No description provided for @addTab.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addTab;

  /// No description provided for @offlineBadge.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get offlineBadge;

  /// No description provided for @offlineReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Offline · Read only'**
  String get offlineReadOnly;

  /// No description provided for @offlineRoomSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Offline · {roomLink}'**
  String offlineRoomSubtitle(String roomLink);

  /// No description provided for @selectChatPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Select a chat to start messaging'**
  String get selectChatPlaceholder;

  /// No description provided for @editGroupInfo.
  ///
  /// In en, this message translates to:
  /// **'Edit Group Info'**
  String get editGroupInfo;

  /// No description provided for @groupInfo.
  ///
  /// In en, this message translates to:
  /// **'Group Info'**
  String get groupInfo;

  /// No description provided for @groupMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get groupMembers;

  /// No description provided for @groupHost.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get groupHost;

  /// No description provided for @groupMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get groupMember;

  /// No description provided for @noGroupDescription.
  ///
  /// In en, this message translates to:
  /// **'No description'**
  String get noGroupDescription;

  /// No description provided for @noGroupMembers.
  ///
  /// In en, this message translates to:
  /// **'No members to show'**
  String get noGroupMembers;

  /// No description provided for @unknownMember.
  ///
  /// In en, this message translates to:
  /// **'Unknown member'**
  String get unknownMember;

  /// No description provided for @roleManagement.
  ///
  /// In en, this message translates to:
  /// **'Role Management'**
  String get roleManagement;

  /// No description provided for @createRole.
  ///
  /// In en, this message translates to:
  /// **'Create Role'**
  String get createRole;

  /// No description provided for @createNewRole.
  ///
  /// In en, this message translates to:
  /// **'Create New Role'**
  String get createNewRole;

  /// No description provided for @editRole.
  ///
  /// In en, this message translates to:
  /// **'Edit Role'**
  String get editRole;

  /// No description provided for @defaultRole.
  ///
  /// In en, this message translates to:
  /// **'Default role'**
  String get defaultRole;

  /// No description provided for @noRolePermissions.
  ///
  /// In en, this message translates to:
  /// **'No permissions'**
  String get noRolePermissions;

  /// No description provided for @roleName.
  ///
  /// In en, this message translates to:
  /// **'Role Name'**
  String get roleName;

  /// No description provided for @roleColor.
  ///
  /// In en, this message translates to:
  /// **'Role Color'**
  String get roleColor;

  /// No description provided for @accessGroupLink.
  ///
  /// In en, this message translates to:
  /// **'Access to Group Link'**
  String get accessGroupLink;

  /// No description provided for @deleteMembers.
  ///
  /// In en, this message translates to:
  /// **'Delete Members'**
  String get deleteMembers;

  /// No description provided for @assignRole.
  ///
  /// In en, this message translates to:
  /// **'Assign Role'**
  String get assignRole;

  /// No description provided for @noRole.
  ///
  /// In en, this message translates to:
  /// **'No role'**
  String get noRole;

  /// No description provided for @removeMember.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeMember;

  /// No description provided for @deleteMember.
  ///
  /// In en, this message translates to:
  /// **'Delete Member'**
  String get deleteMember;

  /// No description provided for @reply.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get reply;

  /// No description provided for @recordingVoiceNote.
  ///
  /// In en, this message translates to:
  /// **'Recording...'**
  String get recordingVoiceNote;

  /// No description provided for @stopVoiceRecording.
  ///
  /// In en, this message translates to:
  /// **'Stop recording'**
  String get stopVoiceRecording;

  /// No description provided for @microphonePermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission is required to record a voice message.'**
  String get microphonePermissionDenied;

  /// No description provided for @voiceMessage.
  ///
  /// In en, this message translates to:
  /// **'Voice message'**
  String get voiceMessage;

  /// No description provided for @recordVoiceMessage.
  ///
  /// In en, this message translates to:
  /// **'Record voice message'**
  String get recordVoiceMessage;

  /// No description provided for @voiceMessageSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send voice message: {error}'**
  String voiceMessageSendFailed(String error);

  /// No description provided for @cancelVoiceRecording.
  ///
  /// In en, this message translates to:
  /// **'Cancel recording'**
  String get cancelVoiceRecording;

  /// No description provided for @lockVoiceRecording.
  ///
  /// In en, this message translates to:
  /// **'Lock recording'**
  String get lockVoiceRecording;

  /// No description provided for @sendVoiceMessage.
  ///
  /// In en, this message translates to:
  /// **'Send voice message'**
  String get sendVoiceMessage;

  /// No description provided for @cancelVoiceUpload.
  ///
  /// In en, this message translates to:
  /// **'Cancel voice message upload'**
  String get cancelVoiceUpload;

  /// No description provided for @playVoiceMessage.
  ///
  /// In en, this message translates to:
  /// **'Play voice message'**
  String get playVoiceMessage;

  /// No description provided for @pauseVoiceMessage.
  ///
  /// In en, this message translates to:
  /// **'Pause voice message'**
  String get pauseVoiceMessage;

  /// No description provided for @slideUpToLock.
  ///
  /// In en, this message translates to:
  /// **'Slide up to lock'**
  String get slideUpToLock;

  /// No description provided for @slideLeftToCancel.
  ///
  /// In en, this message translates to:
  /// **'Slide left to cancel'**
  String get slideLeftToCancel;

  /// No description provided for @noGroupAccess.
  ///
  /// In en, this message translates to:
  /// **'You do not have access to this group'**
  String get noGroupAccess;

  /// No description provided for @copyLanLink.
  ///
  /// In en, this message translates to:
  /// **'Copy LAN Link'**
  String get copyLanLink;

  /// No description provided for @copyPublicLink.
  ///
  /// In en, this message translates to:
  /// **'Copy Public Link'**
  String get copyPublicLink;

  /// No description provided for @publicLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Public link copied!'**
  String get publicLinkCopied;

  /// No description provided for @publicIpDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter Public IP'**
  String get publicIpDialogTitle;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @copyExternalLink.
  ///
  /// In en, this message translates to:
  /// **'Copy External Link'**
  String get copyExternalLink;

  /// No description provided for @publicIpNotSet.
  ///
  /// In en, this message translates to:
  /// **'Public IP not set'**
  String get publicIpNotSet;

  /// No description provided for @externalLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'External link copied — share it with users outside your network.'**
  String get externalLinkCopied;

  /// No description provided for @groupName.
  ///
  /// In en, this message translates to:
  /// **'Group Name'**
  String get groupName;

  /// No description provided for @groupDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get groupDescription;

  /// No description provided for @publicIpField.
  ///
  /// In en, this message translates to:
  /// **'Public IP (Router)'**
  String get publicIpField;

  /// No description provided for @publicIpHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., 203.0.113.5'**
  String get publicIpHint;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @unreadMessages.
  ///
  /// In en, this message translates to:
  /// **'Unread Messages'**
  String get unreadMessages;

  /// No description provided for @rehostRoomTitle.
  ///
  /// In en, this message translates to:
  /// **'Re-host \"{roomName}\"?'**
  String rehostRoomTitle(String roomName);

  /// No description provided for @rehostRoomBody.
  ///
  /// In en, this message translates to:
  /// **'Your server for this group is offline (the app was restarted or the room was closed). Re-host it now with the same room code, or view the saved history read-only?'**
  String get rehostRoomBody;

  /// No description provided for @rehostDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Re-host Room?'**
  String get rehostDialogTitle;

  /// No description provided for @rehostDialogMessage.
  ///
  /// In en, this message translates to:
  /// **'Your server for this group is offline. Would you like to restart it?'**
  String get rehostDialogMessage;

  /// No description provided for @viewHistory.
  ///
  /// In en, this message translates to:
  /// **'View history'**
  String get viewHistory;

  /// No description provided for @rehostRoom.
  ///
  /// In en, this message translates to:
  /// **'Re-host'**
  String get rehostRoom;

  /// No description provided for @deleteRoomTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{roomName}\"?'**
  String deleteRoomTitle(String roomName);

  /// No description provided for @deleteRoomBody.
  ///
  /// In en, this message translates to:
  /// **'The room and its local chat history will be removed from this device. Other members are not affected.'**
  String get deleteRoomBody;

  /// No description provided for @deleteChatTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Chat?'**
  String get deleteChatTitle;

  /// No description provided for @deleteChatConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this room? This action cannot be undone.'**
  String get deleteChatConfirmation;

  /// No description provided for @deleteChatCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get deleteChatCancel;

  /// No description provided for @deleteChatAction.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteChatAction;

  /// No description provided for @gallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get gallery;

  /// No description provided for @files.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get files;

  /// No description provided for @photoPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Photo access is required to select a group picture. Allow access in app settings and try again.'**
  String get photoPermissionDenied;

  /// No description provided for @copyText.
  ///
  /// In en, this message translates to:
  /// **'Copy Text'**
  String get copyText;

  /// No description provided for @textCopied.
  ///
  /// In en, this message translates to:
  /// **'Text Copied!'**
  String get textCopied;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fa'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fa':
      return AppLocalizationsFa();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
