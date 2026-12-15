/// Legacy integer colour tokens, remapped onto the Calfit AI "VOLT" palette.
/// New code should use `CF` / `context.cf` from `core/theme/cf_tokens.dart`.
class AppColors {
  // Primary = electric volt
  static const primary = 0xFFC6F432;
  static const primaryDark = 0xFF4F6B00;
  static const primaryLight = 0xFFDDFB7A;

  static const secondary = 0xFF2FD5F5;
  static const secondaryDark = 0xFF0FA3C0;
  static const secondaryLight = 0xFF8AEBFB;

  static const accent = 0xFFC6F432;

  // Former onboarding/auth purple → ink (high-contrast athletic CTA colour)
  static const authPurple = 0xFF0A0A0B;
  static const authPurpleLight = 0xFF2A2A2E;
  static const authPurpleBg = 0xFFEAEAE4;
  static const authPurpleTip = 0xFFF1FBD2;
  static const authPurpleDark = 0xFF000000;

  // Background
  static const background = 0xFFF2F2EE;
  static const backgroundLight = 0xFFFFFFFF;
  static const authBackground = 0xFFF2F2EE;

  // Surface
  static const surface = 0xFFFFFFFF;
  static const surfaceLight = 0xFFF7F7F3;

  // Card
  static const card = 0xFFEAEAE4;
  static const cardLight = 0xFFF7F7F3;
  static const authCardBg = 0xFFF7F7F3;

  // Status
  static const success = 0xFF3DDC84;
  static const warning = 0xFFFFB627;
  static const error = 0xFFFF453A;

  // Text
  static const textPrimary = 0xFF0A0A0B;
  static const textSecondary = 0xFF5C5C60;
  static const textTertiary = 0xFF8E8E93;
  static const authHeadline = 0xFF0A0A0B;
  static const authBody = 0xFF5C5C60;

  // Borders
  static const borderLight = 0xFF2A2A2E;
  static const borderDark = 0xFF1F1F22;
  static const authBorder = 0xFFE0E0D8;

  // Icon backgrounds
  static const authIconBg = 0xFFEAEAE4;
  static const authDotInactive = 0xFFD5D5CC;

  // Gradients (volt → mint)
  static const gradientStart = 0xFFC6F432;
  static const gradientEnd = 0xFF7EE8A0;

  // Gamification
  static const xpGold = 0xFFFFD23F;
  static const streakOrange = 0xFFFF6B2C;
  static const rareBlue = 0xFF3D9BFF;
  static const epicPurple = 0xFFB98CFF;
  static const legendaryRed = 0xFFFF453A;
}
