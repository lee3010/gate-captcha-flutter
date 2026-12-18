import 'dart:ui';

import 'package:flutter/widgets.dart';

/// Every piece of text the GateCaptcha widgets show, in one place.
///
/// The widgets pick a built-in translation from the app's current locale
/// (English, Simplified Chinese, Traditional Chinese, Thai, Vietnamese), so
/// a host app needs no translation work of its own. To force a language pass
/// `language: 'th'`; to reword a single label pass
/// `strings: GateCaptchaStrings.of('th').copyWith(checkboxLabel: '...')`.
class GateCaptchaStrings {
  /// Language tag of this set, e.g. `en`, `zh`, `zh-Hant`, `th`, `vi`.
  final String language;

  /// The one-tap checkbox, before it is ticked.
  final String checkboxLabel;
  final String checking;
  final String verified;

  /// The checkbox after a failed check; tapping it tries again.
  final String checkFailed;

  /// Title and one-line instruction of the puzzle dialog.
  final String puzzleTitle;
  final String puzzleMessage;

  /// Shown inside the empty slider track.
  final String slideHint;

  /// Banner over the puzzle image after a drag.
  final String puzzleSolved;
  final String puzzleFailed;

  final String loading;
  final String loadError;
  final String retry;
  final String close;

  /// Screen-reader label of the slider handle.
  final String sliderLabel;

  /// Shown when GateCaptcha can't be reached.
  final String offline;
  final String tooManyAttempts;

  /// The key is blocked, over quota or not allowed for this app. The error
  /// code is added after it, so the app's support team can look it up.
  final String unavailable;

  /// A check or puzzle that waited too long.
  final String expired;

  /// "Can't do this puzzle?": the link under the puzzle to the accessible
  /// check (no puzzle, a few seconds of background work instead).
  final String altLink;

  /// Shown while the accessible check runs.
  final String altChecking;

  /// The key asks everyone to do the puzzle (`CAP_2007`).
  final String altNotAllowed;

  /// The customer's privacy and terms links under the logo (set in the
  /// GateCaptcha console, under the key's Branding).
  final String privacy;
  final String terms;

  /// Tap in order: shown before the strip of icons to tap.
  final String clickInstruction;

  /// Win the line: "You are [piece]. Tap the square that wins."
  final String lineYouAre;
  final String lineInstruction;

  /// Screen-reader label of the picture in the tap puzzles.
  final String tapPictureLabel;

  /// Rotate: shown above the round picture.
  final String rotateInstruction;

  const GateCaptchaStrings({
    required this.language,
    required this.checkboxLabel,
    required this.checking,
    required this.verified,
    required this.checkFailed,
    required this.puzzleTitle,
    required this.puzzleMessage,
    required this.slideHint,
    required this.puzzleSolved,
    required this.puzzleFailed,
    required this.loading,
    required this.loadError,
    required this.retry,
    required this.close,
    required this.sliderLabel,
    required this.offline,
    required this.tooManyAttempts,
    required this.unavailable,
    required this.expired,
    this.altLink = "Can't do this puzzle?",
    this.altChecking = 'Checking your device instead. This can take a few seconds.',
    this.altNotAllowed = 'This app asks everyone to do the puzzle.',
    this.privacy = 'Privacy',
    this.terms = 'Terms',
    this.clickInstruction = 'Tap the icons in this order:',
    this.lineYouAre = 'You are',
    this.lineInstruction = 'Tap the square that wins.',
    this.tapPictureLabel = "Puzzle picture. If you can't tap it, use \"Can't do this puzzle?\" below.",
    this.rotateInstruction = 'Turn the picture until it is upright.',
  });

  static const en = GateCaptchaStrings(
    language: 'en',
    checkboxLabel: "I'm human",
    checking: 'Checking...',
    verified: 'Verified',
    checkFailed: "Couldn't check. Tap to try again.",
    puzzleTitle: 'Quick check',
    puzzleMessage: 'Slide the piece into place to continue.',
    slideHint: 'Drag to complete the puzzle',
    puzzleSolved: 'Verified',
    puzzleFailed: 'Not quite - try again',
    loading: 'Loading puzzle...',
    loadError: "Couldn't load the puzzle. Check your connection.",
    retry: 'Retry',
    close: 'Close',
    sliderLabel: 'Puzzle slider',
    offline: "Couldn't connect. Check your connection.",
    tooManyAttempts: 'Too many attempts. Wait a moment and try again.',
    unavailable: 'Verification is unavailable right now.',
    expired: 'This check expired. Please try again.',
  );

  static const zh = GateCaptchaStrings(
    language: 'zh',
    checkboxLabel: '我是真人',
    checking: '正在验证…',
    verified: '验证成功',
    checkFailed: '验证失败，点击重试',
    puzzleTitle: '安全验证',
    puzzleMessage: '拖动滑块，将拼图移到缺口处',
    slideHint: '拖动滑块完成拼图',
    puzzleSolved: '验证成功',
    puzzleFailed: '未对齐，请重试',
    loading: '正在加载拼图…',
    loadError: '拼图加载失败，请检查网络连接',
    retry: '重试',
    close: '关闭',
    sliderLabel: '拼图滑块',
    offline: '无法连接，请检查网络',
    tooManyAttempts: '尝试次数过多，请稍后再试',
    unavailable: '验证服务暂不可用',
    expired: '验证已过期，请重试',
    altLink: '无法完成拼图？',
    altChecking: '正在改为检查您的设备，可能需要几秒钟。',
    altNotAllowed: '此应用要求所有人完成拼图验证。',
    privacy: '隐私',
    terms: '条款',
    clickInstruction: '请按以下顺序点击图标：',
    lineYouAre: '你是',
    lineInstruction: '点击能连成一线的格子。',
    rotateInstruction: '拖动滑块，把图片转正。',
    tapPictureLabel: '拼图图片。如无法点击，请使用下方的“无法完成拼图？”。',
  );

  static const zhHant = GateCaptchaStrings(
    language: 'zh-Hant',
    checkboxLabel: '我是真人',
    checking: '正在驗證…',
    verified: '驗證成功',
    checkFailed: '驗證失敗，點擊重試',
    puzzleTitle: '安全驗證',
    puzzleMessage: '拖動滑塊，將拼圖移到缺口處',
    slideHint: '拖動滑塊完成拼圖',
    puzzleSolved: '驗證成功',
    puzzleFailed: '未對齊，請重試',
    loading: '正在載入拼圖…',
    loadError: '拼圖載入失敗，請檢查網路連線',
    retry: '重試',
    close: '關閉',
    sliderLabel: '拼圖滑塊',
    offline: '無法連線，請檢查網路',
    tooManyAttempts: '嘗試次數過多，請稍後再試',
    unavailable: '驗證服務暫時無法使用',
    expired: '驗證已過期，請重試',
    altLink: '無法完成拼圖？',
    altChecking: '正在改為檢查您的裝置，可能需要幾秒鐘。',
    altNotAllowed: '此應用程式要求所有人完成拼圖驗證。',
    privacy: '隱私',
    terms: '條款',
    clickInstruction: '請按以下順序點擊圖示：',
    lineYouAre: '你是',
    lineInstruction: '點擊能連成一線的格子。',
    rotateInstruction: '拖動滑塊，把圖片轉正。',
    tapPictureLabel: '拼圖圖片。如無法點擊，請使用下方的「無法完成拼圖？」。',
  );

  static const th = GateCaptchaStrings(
    language: 'th',
    checkboxLabel: 'ฉันเป็นมนุษย์',
    checking: 'กำลังตรวจสอบ...',
    verified: 'ยืนยันแล้ว',
    checkFailed: 'ตรวจสอบไม่สำเร็จ แตะเพื่อลองอีกครั้ง',
    puzzleTitle: 'ตรวจสอบความปลอดภัย',
    puzzleMessage: 'เลื่อนชิ้นส่วนให้เข้าที่เพื่อดำเนินการต่อ',
    slideHint: 'ลากเพื่อต่อภาพให้สมบูรณ์',
    puzzleSolved: 'ยืนยันแล้ว',
    puzzleFailed: 'ยังไม่ตรง ลองอีกครั้ง',
    loading: 'กำลังโหลดภาพ...',
    loadError: 'โหลดภาพไม่สำเร็จ โปรดตรวจสอบการเชื่อมต่อ',
    retry: 'ลองอีกครั้ง',
    close: 'ปิด',
    sliderLabel: 'แถบเลื่อนต่อภาพ',
    offline: 'เชื่อมต่อไม่ได้ โปรดตรวจสอบอินเทอร์เน็ต',
    tooManyAttempts: 'ลองหลายครั้งเกินไป โปรดรอสักครู่แล้วลองใหม่',
    unavailable: 'ระบบยืนยันตัวตนไม่พร้อมใช้งานในขณะนี้',
    expired: 'การตรวจสอบหมดเวลา โปรดลองอีกครั้ง',
    altLink: 'ทำภาพต่อนี้ไม่ได้ใช่ไหม',
    altChecking: 'กำลังตรวจสอบอุปกรณ์ของคุณแทน อาจใช้เวลาสักครู่',
    altNotAllowed: 'แอปนี้ให้ทุกคนทำภาพต่อ',
    privacy: 'ความเป็นส่วนตัว',
    terms: 'ข้อกำหนด',
    clickInstruction: 'แตะไอคอนตามลำดับนี้:',
    lineYouAre: 'คุณคือ',
    lineInstruction: 'แตะช่องที่ทำให้ชนะ',
    rotateInstruction: 'หมุนรูปภาพจนกว่าจะตั้งตรง',
    tapPictureLabel: 'ภาพปริศนา หากแตะไม่ได้ ให้ใช้ "ทำภาพต่อนี้ไม่ได้ใช่ไหม" ด้านล่าง',
  );

  static const vi = GateCaptchaStrings(
    language: 'vi',
    checkboxLabel: 'Tôi là người thật',
    checking: 'Đang kiểm tra...',
    verified: 'Đã xác minh',
    checkFailed: 'Không kiểm tra được. Chạm để thử lại.',
    puzzleTitle: 'Xác minh bảo mật',
    puzzleMessage: 'Kéo mảnh ghép vào đúng chỗ để tiếp tục.',
    slideHint: 'Kéo để hoàn thành ghép hình',
    puzzleSolved: 'Đã xác minh',
    puzzleFailed: 'Chưa khớp, hãy thử lại',
    loading: 'Đang tải hình...',
    loadError: 'Không tải được hình. Hãy kiểm tra kết nối.',
    retry: 'Thử lại',
    close: 'Đóng',
    sliderLabel: 'Thanh trượt ghép hình',
    offline: 'Không kết nối được. Hãy kiểm tra mạng.',
    tooManyAttempts: 'Thử quá nhiều lần. Vui lòng đợi một lát rồi thử lại.',
    unavailable: 'Dịch vụ xác minh tạm thời không khả dụng.',
    expired: 'Lượt kiểm tra đã hết hạn. Vui lòng thử lại.',
    altLink: 'Không làm được ghép hình?',
    altChecking: 'Đang kiểm tra thiết bị của bạn thay thế. Việc này có thể mất vài giây.',
    altNotAllowed: 'Ứng dụng này yêu cầu mọi người làm ghép hình.',
    privacy: 'Quyền riêng tư',
    terms: 'Điều khoản',
    clickInstruction: 'Chạm các biểu tượng theo thứ tự này:',
    lineYouAre: 'Bạn là',
    lineInstruction: 'Chạm vào ô giúp bạn thắng.',
    rotateInstruction: 'Xoay hình cho đến khi hình đứng thẳng.',
    tapPictureLabel: 'Hình ghép. Nếu không chạm được, hãy dùng "Không làm được ghép hình?" bên dưới.',
  );

  /// The built-in languages, by tag.
  static const Map<String, GateCaptchaStrings> builtIn = {
    'en': en,
    'zh': zh,
    'zh-Hant': zhHant,
    'th': th,
    'vi': vi,
  };

  /// The built-in set for a language tag such as `th`, `zh-CN`, `zh_TW`,
  /// `zh-Hant-HK` or `vi-VN`. Unknown languages fall back to English.
  static GateCaptchaStrings of(String? language) {
    if (language == null || language.trim().isEmpty) return en;
    final parts = language.trim().replaceAll('_', '-').split('-');
    final code = parts.first.toLowerCase();
    if (code == 'zh') {
      final rest = parts.skip(1).map((p) => p.toLowerCase()).toSet();
      final traditional =
          rest.contains('hant') || (!rest.contains('hans') && rest.intersection({'tw', 'hk', 'mo'}).isNotEmpty);
      return traditional ? zhHant : zh;
    }
    return builtIn[code] ?? en;
  }

  /// The built-in set for a Flutter [Locale].
  static GateCaptchaStrings forLocale(Locale? locale) {
    if (locale == null) return en;
    return of([locale.languageCode, locale.scriptCode, locale.countryCode].whereType<String>().join('-'));
  }

  /// The message to show for an error code from the GateCaptcha API
  /// (`CAP_xxxx`), or for a connection failure when [code] is null.
  String messageFor(String? code) {
    switch (code) {
      case null:
        return offline;
      case 'CAP_1007':
        return tooManyAttempts;
      case 'CAP_2001':
        return expired;
      case 'CAP_2007':
        return altNotAllowed;
      default:
        return '$unavailable ($code)';
    }
  }

  GateCaptchaStrings copyWith({
    String? checkboxLabel,
    String? checking,
    String? verified,
    String? checkFailed,
    String? puzzleTitle,
    String? puzzleMessage,
    String? slideHint,
    String? puzzleSolved,
    String? puzzleFailed,
    String? loading,
    String? loadError,
    String? retry,
    String? close,
    String? sliderLabel,
    String? offline,
    String? tooManyAttempts,
    String? unavailable,
    String? expired,
    String? altLink,
    String? altChecking,
    String? altNotAllowed,
    String? privacy,
    String? terms,
    String? clickInstruction,
    String? lineYouAre,
    String? lineInstruction,
    String? tapPictureLabel,
    String? rotateInstruction,
  }) =>
      GateCaptchaStrings(
        language: language,
        checkboxLabel: checkboxLabel ?? this.checkboxLabel,
        checking: checking ?? this.checking,
        verified: verified ?? this.verified,
        checkFailed: checkFailed ?? this.checkFailed,
        puzzleTitle: puzzleTitle ?? this.puzzleTitle,
        puzzleMessage: puzzleMessage ?? this.puzzleMessage,
        slideHint: slideHint ?? this.slideHint,
        puzzleSolved: puzzleSolved ?? this.puzzleSolved,
        puzzleFailed: puzzleFailed ?? this.puzzleFailed,
        loading: loading ?? this.loading,
        loadError: loadError ?? this.loadError,
        retry: retry ?? this.retry,
        close: close ?? this.close,
        sliderLabel: sliderLabel ?? this.sliderLabel,
        offline: offline ?? this.offline,
        tooManyAttempts: tooManyAttempts ?? this.tooManyAttempts,
        unavailable: unavailable ?? this.unavailable,
        expired: expired ?? this.expired,
        altLink: altLink ?? this.altLink,
        altChecking: altChecking ?? this.altChecking,
        altNotAllowed: altNotAllowed ?? this.altNotAllowed,
        privacy: privacy ?? this.privacy,
        terms: terms ?? this.terms,
        clickInstruction: clickInstruction ?? this.clickInstruction,
        lineYouAre: lineYouAre ?? this.lineYouAre,
        lineInstruction: lineInstruction ?? this.lineInstruction,
        tapPictureLabel: tapPictureLabel ?? this.tapPictureLabel,
        rotateInstruction: rotateInstruction ?? this.rotateInstruction,
      );
}

/// The strings a widget should use: [strings] if the app gave a full set,
/// else the built-in set for [language], else for the app's current locale.
GateCaptchaStrings resolveGateCaptchaStrings(BuildContext context, {String? language, GateCaptchaStrings? strings}) {
  if (strings != null) return strings;
  if (language != null) return GateCaptchaStrings.of(language);
  return GateCaptchaStrings.forLocale(Localizations.maybeLocaleOf(context) ?? PlatformDispatcher.instance.locale);
}
