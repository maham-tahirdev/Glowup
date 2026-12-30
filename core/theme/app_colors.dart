import 'package:flutter/material.dart';

/// Standee-inspired brand palette and named accent colors for GlowUp.
abstract final class AppColors {
  // Brand gradient & primary accents
  static const Color purple = Color(0xFF9B3FB5);
  static const Color pink = Color(0xFFE8397D);
  static const Color gold = Color(0xFFF5A93A);

  // Extended accent palette
  static const Color teal = Color(0xFF1FA6A0);
  static const Color blue = Color(0xFF3D7BE0);
  static const Color green = Color(0xFF2E9E6B);
  static const Color coral = Color(0xFFF26B5B);

  // Light surfaces & text
  static const Color cream = Color(0xFFFFF5EE);
  static const Color white = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF2A1540);
  static const Color textSecondary = Color(0xFF6E6379);
  static const Color borderLight = Color(0xFFEDE2DC);

  // Dark surfaces & text
  static const Color aubergine = Color(0xFF1E0F2E);
  static const Color aubergineSurface = Color(0xFF2A1740);
  static const Color aubergineCard = Color(0xFF331D4D);
  static const Color textOnDark = Color(0xFFFFF5EE);
  static const Color textSecondaryOnDark = Color(0xFFCBBED6);
  static const Color borderDark = Color(0xFF472C66);

  // Semantic status
  static const Color success = green;
  static const Color warning = gold;
  static const Color error = Color(0xFFD93A4A);

  static const LinearGradient brandGradient = LinearGradient(
    colors: [purple, pink],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient aubergineGradient = LinearGradient(
    colors: [aubergine, Color(0xFF32174D)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}
