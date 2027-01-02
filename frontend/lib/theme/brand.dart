import 'package:flutter/material.dart';

/// FarmYerng brand palette, taken from the logo.
abstract final class Brand {
  static const green = Color(0xFF3F8A3A);
  static const greenDark = Color(0xFF2C6A29);
  static const greenSoft = Color(0xFFE7F2E2);
  static const gold = Color(0xFFD9A62E);
  static const goldSoft = Color(0xFFFBF1D6);
  static const brown = Color(0xFF8A6A1F);
  static const red = Color(0xFFC8463D);
  static const cream = Color(0xFFFFFCF5);
  static const onGold = Color(0xFFFFFDF4);
  static const divider = Color(0xCCE4E1D1);
  static const card = Color(0xFFFFFFFF);
  static const text = Color(0xFF1F2A1C);
  static const textMuted = Color(0xFF6B7366);
  static const border = Color(0xFFEFE8D8);

  /// Placeholder shapes while data loads, and the light end of their pulse.
  static const skeleton = Color(0xFFE4E1D1);
  static const skeletonLight = Color(0xFFF3F1E8);
}

/// Start (splash + onboarding) palette from the Figma "Start" section.
abstract final class StartColors {
  static const gradientTop = Color(0xFFCFEBBE);
  static const gradientBottom = Color(0xFF688E6E);
  static const badge = Color(0xFF05883B);
  static const beige = Color(0xFFE9E7DA);
  static const brandText = Color(0xFF124F2B);
  static const buttonText = Color(0xFF126330);
  static const splashButtonText = Color(0xFF35B82C);
  static const dot = Color(0xD91A4229);

  /// Vertical gradient: solid top colour at 3.6%, bottom colour from 51%.
  static const gradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [gradientTop, gradientBottom],
    stops: [0.0357, 0.5118],
  );
}

/// Customer sign-in palette from the Figma "Customer sign-in" section.
abstract final class AuthColors {
  static const background = Color(0xFFFFFCF5);
  static const heading = Color(0xFF173C29);
  static const body = Color(0xFF536052);
  static const label = Color(0xFF21291E);
  static const border = Color(0xFFDCE1D5);
  static const primary = Color(0xFF2E692F);
  static const soft = Color(0xFFE6EEDC);
  static const chip = Color(0xFFF3EBDD);
  static const linkStrong = Color(0xFF295C1F);
  static const muted = Color(0xFF57614F);
  static const error = Color(0xFFC8463D);

  /// Error banner and highlighted field (Figma "Auth / Error message").
  static const errorSoft = Color(0xFFFBE9E4);
  static const errorText = Color(0xFFA63229);

  /// Card and pill outline on the "Choose account type" screen.
  static const cardBorder = Color(0xFFE9E7DA);

  /// Picture tiles behind the customer (mango) and farmer art.
  static const tileMango = Color(0xFFFFF1CC);
  static const tileFarmer = Color(0xFFE4F3DC);
}

/// Seller app palette from the Figma "Seller app" section.
abstract final class SellerColors {
  static const surface = Color(0xFFFFFCF5);
  static const card = Color(0xFFFFFFFF);
  static const text = Color(0xFF21291E);
  static const muted = Color(0xFF57614F);
  static const border = Color(0xFFE9E7DA);
  static const primary = Color(0xFF2E692F);
  static const secondary = Color(0xFF3F893A);
  static const greenText = Color(0xFF295C1F);
  static const softGreen = Color(0xFFE4F3DC);
  static const softOrange = Color(0xFFFFF1CC);
  static const orangeText = Color(0xFF2E230F);
  static const neutral = Color(0xFFE4E1D1);
  static const accent = Color(0xFFD9A72E);
  static const softError = Color(0xFFF9E2DC);
  static const error = Color(0xFFA63229);
}

/// Colours of the Figma "Customer navigation" pill.
abstract final class CustomerNavColors {
  static const label = Color(0xFF201B15);
  static const pill = Color(0xDEFFFCF5);
  static const pillBorder = Color(0xFFFFFDF7);
  static const selected = Color(0xD1E4E1D1);
  static const shadow = Color(0x33393424);
  static const fadeTop = Color(0x00FFFCF5);
  static const fadeBottom = Color(0xDBFFFCF5);
}

/// Home screen (Figma "Fresh market").
abstract final class HomeColors {
  /// "MANGO SEASON" on the green banner.
  static const bannerLabel = Color(0xFFFFF4D0);
}

/// Checkout and "Order placed" (Figma "Checkout · Ways to pay").
abstract final class CheckoutColors {
  /// Selected option outline, radio and "Change".
  static const selected = Color(0xFF387D2C);
  static const selectedFill = Color(0xFFF1F8EC);
  static const backBorder = Color(0xFFDCE1D5);

  /// Payment option descriptions.
  static const optionText = Color(0xFF697386);
  static const bakong = Color(0xFFD63340);
  static const successTile = Color(0xFFE6EEDC);
  static const dim = Color(0x8C21291E);
}

/// Font families bundled in assets/fonts.
abstract final class Fonts {
  static const inter = 'Inter';
  static const bayon = 'Bayon';
}

/// Spacing scale shared across screens.
abstract final class Spacing {
  static const double half = 2;
  static const double one = 4;
  static const double two = 8;
  static const double three = 16;
  static const double four = 24;
  static const double five = 32;
  static const double six = 64;
}

/// [theme] with the Figma text metrics: Inter's own line height and no added
/// letter spacing, where Material would use 1.43 and 0.25.
ThemeData designText(ThemeData theme) {
  TextStyle? plain(TextStyle? s) => s?.copyWith(height: 1.21, letterSpacing: 0);
  final text = theme.textTheme;
  return theme.copyWith(
    textTheme: text.copyWith(
      bodyLarge: plain(text.bodyLarge),
      bodyMedium: plain(text.bodyMedium),
    ),
  );
}

const double maxContentWidth = 800;

ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: Brand.green,
    brightness: brightness,
    primary: Brand.green,
    secondary: Brand.gold,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: Fonts.inter,
    colorScheme: scheme,
    scaffoldBackgroundColor: brightness == Brightness.light
        ? Brand.cream
        : scheme.surface,
    navigationBarTheme: NavigationBarThemeData(
      indicatorColor: brightness == Brightness.light
          ? Brand.greenSoft
          : scheme.secondaryContainer,
    ),
  );
}
