// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Persian (`fa`).
class AppLocalizationsFa extends AppLocalizations {
  AppLocalizationsFa([String locale = 'fa']) : super(locale);

  @override
  String get appTitle => 'اوپن ویس';

  @override
  String get settings => 'تنظیمات';

  @override
  String get language => 'زبان';

  @override
  String get theme => 'پوسته';

  @override
  String get english => 'انگلیسی';

  @override
  String get persian => 'فارسی';

  @override
  String get systemDefault => 'پیش‌فرض سیستم';

  @override
  String get light => 'روشن';

  @override
  String get dark => 'تیره';

  @override
  String get settingsSubtitle => 'زبان و ظاهر دلخواه خود را انتخاب کنید.';

  @override
  String get storage => 'ذخیره‌سازی';

  @override
  String get storageLocation => 'مسیر ذخیره‌سازی';

  @override
  String get defaultDocuments => 'پیش‌فرض (اسناد)';

  @override
  String get chooseStorageLocation => 'انتخاب پوشه ذخیره‌سازی';

  @override
  String get attachFile => 'پیوست فایل';

  @override
  String get imageAttachment => 'عکس';

  @override
  String get videoAttachment => 'فیلم';

  @override
  String get audioFileAttachment => 'فایل صوتی';

  @override
  String get documentAttachment => 'فایل';

  @override
  String settingsSaveError(String error) {
    return 'ذخیره تنظیمات ممکن نیست: $error';
  }

  @override
  String requestFailed(String error) {
    return 'تکمیل درخواست ممکن نیست: $error';
  }

  @override
  String get connectionFailed =>
      'اتصال برقرار نشد: اتاق پیدا نشد یا نشانی IP نامعتبر است.';

  @override
  String hostingFailed(String error) {
    return 'راه‌اندازی سرور اتاق ممکن نیست: $error';
  }

  @override
  String microphoneFailed(String error) {
    return 'دسترسی به میکروفون ممکن نیست: $error';
  }

  @override
  String get microphoneUnavailable => 'میکروفون پیدا نشد یا دسترسی رد شده است';

  @override
  String get noLocalAddress =>
      'نشانی IPv4 محلی در دسترس نیست. به شبکه متصل شوید و دوباره تلاش کنید.';

  @override
  String get homeTagline => 'گفت‌وگوی صوتی، مستقیم.';

  @override
  String welcomeUser(String name) {
    return 'خوش آمدی، $name.';
  }

  @override
  String get homeDescription =>
      'اتاق بسازید یا با نشانی شبکه به اتاقی بپیوندید.';

  @override
  String get voice => 'صدا';

  @override
  String get chat => 'گفت‌وگو';

  @override
  String get roomSettings => 'تنظیمات اتاق';

  @override
  String get roomName => 'نام اتاق';

  @override
  String get username => 'نام کاربری';

  @override
  String get yourDisplayName => 'نام نمایشی شما';

  @override
  String get chatHistory => 'تاریخچه اتاق‌ها';

  @override
  String get noChatRoomHistory =>
      'هنوز اتاق گفت‌وگویی ندارید. یک اتاق میزبانی کنید یا بپیوندید.';

  @override
  String get hostedRoom => 'میزبانی‌شده';

  @override
  String get joinedRoom => 'پیوسته‌شده';

  @override
  String get sampleChatRoomOne => 'تیم طراحی';

  @override
  String get sampleChatRoomTwo => 'اتاق دوستان';

  @override
  String get sampleChatRoomThree => 'گفت‌وگوی هفتگی';

  @override
  String get hostNewChatRoom => 'میزبانی اتاق گفت‌وگوی جدید';

  @override
  String get joinChatRoom => 'پیوستن به اتاق گفت‌وگو';

  @override
  String get roomLink => 'پیوند اتاق';

  @override
  String get roomLinkHint => 'برای نمونه 192.168.1.10:A7B9X2';

  @override
  String get invalidRoomLink =>
      'پیوند معتبر را با قالب IP:ROOM_CODE وارد کنید.';

  @override
  String get invalidRoomCode => 'کد اتاق باید ۶ حرف یا عدد باشد.';

  @override
  String get chatRoomApprovalPending =>
      'در انتظار تأیید درخواست توسط میزبان...';

  @override
  String get copyRoomLink => 'کپی پیوند اتاق';

  @override
  String get roomLinkCopied => 'پیوند اتاق کپی شد';

  @override
  String get chatRoomDefault => 'اتاق گفت‌وگو';

  @override
  String get hostIp => 'نشانی IP میزبان';

  @override
  String get hostIpHint => 'برای نمونه 192.168.1.10';

  @override
  String get port => 'درگاه';

  @override
  String get turnConfigs => 'تنظیمات TURN';

  @override
  String get noTurnConfigs =>
      'هنوز تنظیماتی وجود ندارد. به‌طور پیش‌فرض از STUN استفاده می‌شود.';

  @override
  String get addTurnConfig => 'افزودن تنظیم TURN';

  @override
  String get deleteSelectedTurnConfig => 'حذف تنظیم TURN';

  @override
  String get showMore => 'نمایش بیشتر';

  @override
  String get showLess => 'نمایش کمتر';

  @override
  String get hostRoom => 'میزبانی اتاق';

  @override
  String get joinRoom => 'پیوستن به اتاق';

  @override
  String get starting => 'در حال شروع...';

  @override
  String get loading => 'در حال بارگذاری...';

  @override
  String get enterValidPort => 'درگاهی بین ۱ تا ۶۵۵۳۵ وارد کنید.';

  @override
  String get enterValidIpv4 =>
      'یک نشانی IPv4 معتبر وارد کنید؛ مانند 192.168.1.10.';

  @override
  String get joinRejected => 'درخواست پیوستن شما توسط میزبان رد شد.';

  @override
  String get systemNotificationJoinRequestTitle => 'درخواست ورود جدید';

  @override
  String systemNotificationJoinRequestBody(String name) {
    return '$name می‌خواهد به اتاق شما بپیوندد.';
  }

  @override
  String get systemNotificationJoinAcceptedTitle => 'درخواست شما تأیید شد';

  @override
  String systemNotificationJoinAcceptedBody(String room) {
    return 'شما به اتاق $room پیوستید.';
  }

  @override
  String get systemNotificationJoinRejectedTitle => 'درخواست ورود رد شد';

  @override
  String get systemNotificationJoinRejectedBody =>
      'میزبان درخواست پیوستن شما را رد کرد.';

  @override
  String couldNotLoadName(String error) {
    return 'بارگذاری نام ذخیره‌شده ممکن نیست: $error';
  }

  @override
  String couldNotLoadTurnConfigs(String error) {
    return 'بارگذاری تنظیمات TURN ممکن نیست: $error';
  }

  @override
  String couldNotSaveName(String error) {
    return 'ذخیره نام ممکن نیست: $error';
  }

  @override
  String couldNotSaveTurnConfig(String error) {
    return 'ذخیره تنظیم TURN ممکن نیست: $error';
  }

  @override
  String couldNotSelectTurnConfig(String error) {
    return 'انتخاب تنظیم TURN ممکن نیست: $error';
  }

  @override
  String get deleteTurnConfigTitle => 'تنظیم TURN حذف شود؟';

  @override
  String deleteTurnConfigConfirm(String name) {
    return '«$name» حذف شود؟ این کار برگشت‌پذیر نیست.';
  }

  @override
  String get cancel => 'لغو';

  @override
  String get delete => 'حذف';

  @override
  String get profileNamePrompt => 'نام شما چیست؟';

  @override
  String get displayName => 'نام نمایشی';

  @override
  String get save => 'ذخیره';

  @override
  String get nameLengthError => 'نامی بین ۱ تا ۴۰ نویسه وارد کنید.';

  @override
  String nameSaveError(String error) {
    return 'ذخیره نام ممکن نیست: $error';
  }

  @override
  String get turnConfigAddTitle => 'افزودن تنظیم TURN';

  @override
  String get turnConfigEditTitle => 'ویرایش تنظیم TURN';

  @override
  String get configName => 'نام تنظیم';

  @override
  String get configNameHint => 'سرور خانگی من';

  @override
  String get turnUrl => 'نشانی TURN';

  @override
  String get turnUrlHint => 'turn:1.2.3.4:5349';

  @override
  String get turnUsername => 'نام کاربری TURN';

  @override
  String get turnPassword => 'گذرواژه TURN';

  @override
  String get turnConfigValidation =>
      'همه موارد را با نشانی TURN و درگاه معتبر تکمیل کنید.';

  @override
  String get waitingApproval => 'در انتظار تأیید میزبان...';

  @override
  String get cancelRequest => 'لغو درخواست';

  @override
  String cancelRequestError(String error) {
    return 'لغو درخواست پیوستن ممکن نیست: $error';
  }

  @override
  String hostingOn(String ip, String port) {
    return 'میزبانی در $ip:$port';
  }

  @override
  String roomAt(String ip, String port) {
    return 'اتاق: $ip:$port';
  }

  @override
  String get youAreHosting => 'شما میزبان هستید';

  @override
  String get connected => 'متصل';

  @override
  String get connectionIssue => 'مشکل اتصال';

  @override
  String get connectionLostReconnecting =>
      'اتصال قطع شد. در حال اتصال دوباره...';

  @override
  String get reconnectFailed => 'اتصال دوباره برقرار نشد. از اتاق خارج شدید.';

  @override
  String get qualityStrong => 'قوی';

  @override
  String get qualityMedium => 'متوسط';

  @override
  String get qualityWeak => 'ضعیف';

  @override
  String shareRoom(String ip, String port) {
    return 'نشانی $ip:$port را با دیگران به اشتراک بگذارید.';
  }

  @override
  String youJoined(String ip, String port) {
    return 'به $ip:$port پیوستید.';
  }

  @override
  String get peopleInRoom => 'افراد حاضر در اتاق';

  @override
  String get waitingMembers => 'در انتظار اعضای اتاق';

  @override
  String get moderator => 'مدیر';

  @override
  String get inRoom => 'در اتاق';

  @override
  String get peerVolume => 'صدای هم‌اتاقی';

  @override
  String get audioDevices => 'دستگاه‌های صوتی';

  @override
  String get inputMicrophone => 'ورودی (میکروفون)';

  @override
  String get outputSpeaker => 'خروجی (بلندگو)';

  @override
  String get defaultDeviceSuffix => 'پیش‌فرض';

  @override
  String get refresh => 'تازه‌سازی فهرست دستگاه‌ها';

  @override
  String get noAudioDevices => 'دستگاه صوتی پیدا نشد.';

  @override
  String get disconnected => 'قطع‌شده';

  @override
  String kickPeerTooltip(String name) {
    return 'اخراج $name';
  }

  @override
  String wantsToJoin(String name) {
    return '$name می‌خواهد بپیوندد';
  }

  @override
  String get reject => 'رد';

  @override
  String get approve => 'تأیید';

  @override
  String get mute => 'بی‌صدا';

  @override
  String get unmute => 'فعال‌کردن صدا';

  @override
  String get leaveRoom => 'خروج از اتاق';

  @override
  String get hostExitRoomPrompt =>
      'می‌خواهید میزبانی این اتاق در پس‌زمینه ادامه پیدا کند یا آن را کاملاً ببندید؟';

  @override
  String get rememberHostExitChoice =>
      'انتخاب من را برای این نشست به خاطر بسپار';

  @override
  String get keepHosting => 'ادامه میزبانی';

  @override
  String get closeRoom => 'بستن اتاق';

  @override
  String get confirmLeaveRoomTitle => 'خروج از اتاق؟';

  @override
  String get confirmLeaveRoomMessage =>
      'آیا مطمئن هستید که می‌خواهید از اتاق خارج شوید؟';

  @override
  String get roomClosed => 'میزبان اتاق را بسته است.';

  @override
  String get kickedFromRoom => 'میزبان شما را از اتاق اخراج کرد.';

  @override
  String couldNotChangeMic(String error) {
    return 'تغییر وضعیت میکروفون ممکن نیست: $error';
  }

  @override
  String couldNotLeaveRoom(String error) {
    return 'خروج صحیح از اتاق ممکن نیست: $error';
  }

  @override
  String couldNotApprove(String error) {
    return 'تأیید درخواست پیوستن ممکن نیست: $error';
  }

  @override
  String couldNotReject(String error) {
    return 'رد درخواست پیوستن ممکن نیست: $error';
  }

  @override
  String kickTitle(String name) {
    return '$name اخراج شود؟';
  }

  @override
  String kickConfirm(String name) {
    return 'آیا مطمئن هستید که می‌خواهید $name را از اتاق خارج کنید؟';
  }

  @override
  String get kick => 'اخراج';

  @override
  String couldNotKick(String name, String error) {
    return 'اخراج $name ممکن نیست: $error';
  }

  @override
  String couldNotReleaseResources(String error) {
    return 'آزادسازی منابع اتاق ممکن نیست: $error';
  }

  @override
  String get roomChat => 'گفت‌وگوی اتاق';

  @override
  String get youWereMentioned => 'شما را نام بردند';

  @override
  String get closeChat => 'بستن گفت‌وگو';

  @override
  String get noChatMessages => 'هنوز پیامی نیست. سلام کنید!';

  @override
  String get typeMessage => 'پیامی بنویسید';

  @override
  String get sendMessage => 'ارسال پیام';

  @override
  String get addEmoji => 'افزودن شکلک';

  @override
  String couldNotSendChatMessage(String error) {
    return 'ارسال پیام ممکن نیست: $error';
  }

  @override
  String get chatsTab => 'چت‌ها';

  @override
  String get addTab => 'افزودن';

  @override
  String get offlineBadge => 'آفلاین';

  @override
  String get offlineReadOnly => 'آفلاین · فقط‌خواندنی';

  @override
  String offlineRoomSubtitle(String roomLink) {
    return 'آفلاین · $roomLink';
  }

  @override
  String get selectChatPlaceholder => 'برای شروع گفت‌وگو یک چت را انتخاب کنید';

  @override
  String get editGroupInfo => 'ویرایش اطلاعات گروه';

  @override
  String get groupInfo => 'اطلاعات گروه';

  @override
  String get groupMembers => 'اعضا';

  @override
  String get groupHost => 'میزبان';

  @override
  String get groupMember => 'عضو';

  @override
  String get noGroupDescription => 'بدون توضیحات';

  @override
  String get noGroupMembers => 'عضوی برای نمایش نیست';

  @override
  String get unknownMember => 'عضو ناشناس';

  @override
  String get roleManagement => 'مدیریت نقش‌ها';

  @override
  String get createRole => 'ایجاد نقش';

  @override
  String get createNewRole => 'ایجاد نقش جدید';

  @override
  String get editRole => 'ویرایش نقش';

  @override
  String get defaultRole => 'نقش پیش‌فرض';

  @override
  String get noRolePermissions => 'بدون دسترسی';

  @override
  String get roleName => 'نام نقش';

  @override
  String get roleColor => 'رنگ نقش';

  @override
  String get accessGroupLink => 'دسترسی به لینک گروه';

  @override
  String get deleteMembers => 'حذف اعضا';

  @override
  String get assignRole => 'تخصیص نقش';

  @override
  String get noRole => 'بدون نقش';

  @override
  String get removeMember => 'حذف';

  @override
  String get deleteMember => 'حذف عضو';

  @override
  String get reply => 'پاسخ';

  @override
  String get recordingVoiceNote => 'در حال ضبط...';

  @override
  String get stopVoiceRecording => 'توقف ضبط';

  @override
  String get microphonePermissionDenied =>
      'برای ضبط پیام صوتی، دسترسی به میکروفون لازم است.';

  @override
  String get voiceMessage => 'پیام صوتی';

  @override
  String get recordVoiceMessage => 'ضبط پیام صوتی';

  @override
  String voiceMessageSendFailed(String error) {
    return 'ارسال پیام صوتی ممکن نشد: $error';
  }

  @override
  String get cancelVoiceRecording => 'لغو ضبط';

  @override
  String get lockVoiceRecording => 'قفل ضبط';

  @override
  String get sendVoiceMessage => 'ارسال پیام صوتی';

  @override
  String get cancelVoiceUpload => 'لغو بارگذاری پیام صوتی';

  @override
  String get playVoiceMessage => 'پخش پیام صوتی';

  @override
  String get pauseVoiceMessage => 'توقف پیام صوتی';

  @override
  String get slideUpToLock => 'برای قفل، به بالا بکشید';

  @override
  String get slideLeftToCancel => 'برای لغو، به چپ بکشید';

  @override
  String get noGroupAccess => 'شما به این گروه دسترسی ندارید';

  @override
  String get copyLanLink => 'کپی لینک شبکه محلی';

  @override
  String get copyPublicLink => 'کپی لینک عمومی';

  @override
  String get publicLinkCopied => 'لینک عمومی کپی شد!';

  @override
  String get publicIpDialogTitle => 'IP عمومی را وارد کنید';

  @override
  String get copy => 'کپی';

  @override
  String get copyExternalLink => 'کپی لینک خارجی';

  @override
  String get publicIpNotSet => 'IP عمومی تنظیم نشده است';

  @override
  String get externalLinkCopied =>
      'لینک خارجی کپی شد — آن را با کاربران خارج از شبکه به اشتراک بگذارید.';

  @override
  String get groupName => 'نام گروه';

  @override
  String get groupDescription => 'توضیحات';

  @override
  String get publicIpField => 'IP عمومی (روتر)';

  @override
  String get publicIpHint => 'مثلاً 203.0.113.5';

  @override
  String get today => 'امروز';

  @override
  String get yesterday => 'دیروز';

  @override
  String get unreadMessages => 'پیام‌های خوانده نشده';

  @override
  String rehostRoomTitle(String roomName) {
    return 'میزبانی مجدد \"$roomName\"؟';
  }

  @override
  String get rehostRoomBody =>
      'سرور این گروه آفلاین است (اپلیکیشن دوباره راه‌اندازی شده یا اتاق بسته شده است). اکنون با همان کد اتاق میزبان شوید، یا تاریخچه ذخیره‌شده را فقط‌خواندنی ببینید؟';

  @override
  String get rehostDialogTitle => 'میزبانی مجدد اتاق؟';

  @override
  String get rehostDialogMessage =>
      'سرور شما برای این گروه آفلاین است. آیا می‌خواهید آن را دوباره راه‌اندازی کنید؟';

  @override
  String get viewHistory => 'مشاهده تاریخچه';

  @override
  String get rehostRoom => 'میزبانی مجدد';

  @override
  String deleteRoomTitle(String roomName) {
    return '\"$roomName\" حذف شود؟';
  }

  @override
  String get deleteRoomBody =>
      'این اتاق و تاریخچه گفت‌وگوی محلی آن از این دستگاه حذف می‌شود. سایر اعضا تحت تأثیر قرار نمی‌گیرند.';

  @override
  String get deleteChatTitle => 'حذف چت؟';

  @override
  String get deleteChatConfirmation => 'آیا از حذف این اتاق مطمئن هستید؟';

  @override
  String get deleteChatCancel => 'انصراف';

  @override
  String get deleteChatAction => 'حذف';

  @override
  String get gallery => 'گالری';

  @override
  String get files => 'فایل‌ها';

  @override
  String get photoPermissionDenied =>
      'برای انتخاب تصویر گروه، اجازه دسترسی به عکس‌ها لازم است. دسترسی را در تنظیمات برنامه فعال کنید و دوباره تلاش کنید.';

  @override
  String get copyText => 'کپی متن';

  @override
  String get textCopied => 'متن کپی شد!';
}
