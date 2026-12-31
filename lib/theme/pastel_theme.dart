import 'package:material_ui/material_ui.dart';

class PastelColors {
  static bool isDark = false;

  static Color get creamBg =>
      isDark ? const Color(0xFF1E1B1A) : const Color(0xFFFFFBF4);
  static Color get cardBg =>
      isDark ? const Color(0xFF2A2624) : const Color(0xFFFFFFFF);
  static Color get cardBorder =>
      isDark ? const Color(0xFF3D3633) : const Color(0xFFF0E6D8);
  static Color get softSurface =>
      isDark ? const Color(0xFF332E2B) : const Color(0xFFFFF6EA);

  static Color get ink =>
      isDark ? const Color(0xFFF5EEE8) : const Color(0xFF2D2424);
  static Color get muted =>
      isDark ? const Color(0xFFB5A99F) : const Color(0xFF7A6D66);

  static Color get mintPrimary =>
      isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0F9D8A);
  static Color get mintDeep =>
      isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E);
  static Color get mintSoft =>
      isDark ? const Color(0xFF1D3B37) : const Color(0xFFD6F5EC);

  static Color get peachStart =>
      isDark ? const Color(0xFF3E2D28) : const Color(0xFFFFE5D4);
  static Color get blushEnd =>
      isDark ? const Color(0xFF3D2935) : const Color(0xFFFFDCE8);
  static Color get skyMint =>
      isDark ? const Color(0xFF1E3738) : const Color(0xFFD5F3EC);
  static Color get skySoft =>
      isDark ? const Color(0xFF1E3342) : const Color(0xFFE0F2FE);
  static Color get butterYellow =>
      isDark ? const Color(0xFF3D341E) : const Color(0xFFFFF3C4);
  static Color get lavenderSoft =>
      isDark ? const Color(0xFF2F2742) : const Color(0xFFEDE9FE);

  static Color get income =>
      isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
  static Color get incomeSoft =>
      isDark ? const Color(0xFF19382C) : const Color(0xFFD1FAE5);
  static Color get expense =>
      isDark ? const Color(0xFFFB7185) : const Color(0xFFE11D48);
  static Color get expenseSoft =>
      isDark ? const Color(0xFF40212A) : const Color(0xFFFFE4E6);
  static Color get savings =>
      isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
  static Color get savingsSoft =>
      isDark ? const Color(0xFF3F321B) : const Color(0xFFFEF3C7);
}
