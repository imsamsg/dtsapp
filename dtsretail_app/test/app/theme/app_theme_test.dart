import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dtsretail_app/app/theme/app_theme.dart';

void main() {
  test('uses the Figma indigo and slate palette', () {
    expect(AppColors.primary, const Color(0xFF4338CA));
    expect(AppColors.backgroundLight, const Color(0xFFF4F5FA));
    expect(AppColors.textPrimary, const Color(0xFF192137));
    expect(AppColors.textSecondary, const Color(0xFF687187));
  });

  test('defines readable light and dark theme surfaces', () {
    expect(appThemeLight.scaffoldBackgroundColor, AppColors.backgroundLight);
    expect(appThemeDark.scaffoldBackgroundColor, AppColors.backgroundDark);
    expect(appThemeLight.cardTheme.shape, isA<RoundedRectangleBorder>());
    expect(appThemeDark.cardTheme.shape, isA<RoundedRectangleBorder>());
  });
}
