import 'package:flutter/material.dart';

import '../../theme/brand.dart';
import 'auth_layout.dart';

/// 56px pill button. Disabled when [onPressed] is null (soft green, dark text).
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return SizedBox(
      height: 56,
      child: FilledButton(
        onPressed: enabled ? onPressed : null,
        style: FilledButton.styleFrom(
          backgroundColor: AuthColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: loading
              ? AuthColors.primary
              : AuthColors.soft,
          disabledForegroundColor: loading ? Colors.white : AuthColors.heading,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: Fonts.inter,
            fontSize: 15,
            height: 20 / 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: loading
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white,
                ),
              )
            : Text(label),
      ),
    );
  }
}

/// Green semibold text link with a comfortable tap target.
class AuthLink extends StatelessWidget {
  const AuthLink(this.label, {super.key, required this.onTap, this.size = 13});

  final String label;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Text(
          label,
          style: TextStyle(
            fontSize: size,
            height: 18 / 13,
            fontWeight: FontWeight.w600,
            color: AuthColors.primary,
          ),
        ),
      ),
    );
  }
}

/// "Don’t have an account? Create Account" style row.
class AuthPrompt extends StatelessWidget {
  const AuthPrompt({
    super.key,
    required this.prompt,
    required this.action,
    required this.onTap,
  });

  final String prompt;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 5,
      children: [
        Text(
          prompt,
          style: const TextStyle(
            fontSize: 13,
            height: 18 / 13,
            color: AuthColors.body,
          ),
        ),
        AuthLink(action, onTap: onTap),
      ],
    );
  }
}

/// ── OR CONTINUE WITH ── divider.
class AuthOrDivider extends StatelessWidget {
  const AuthOrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: Divider(height: 1, color: AuthColors.border)),
        SizedBox(width: 11),
        Text(
          'OR CONTINUE WITH',
          style: TextStyle(
            fontSize: 10,
            height: 16 / 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.15,
            color: AuthColors.body,
          ),
        ),
        SizedBox(width: 11),
        Expanded(child: Divider(height: 1, color: AuthColors.border)),
      ],
    );
  }
}

/// Apple / Google / Telegram buttons.
class AuthSocialButtons extends StatelessWidget {
  const AuthSocialButtons({super.key, required this.onSelected});

  final ValueChanged<String> onSelected;

  static const _providers = [
    ('apple', 'Apple'),
    ('google', 'Google'),
    ('telegram', 'Telegram'),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < _providers.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 47,
              child: OutlinedButton(
                onPressed: () => onSelected(_providers[i].$2),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AuthColors.label,
                  side: const BorderSide(color: AuthColors.border),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AuthIcon(_providers[i].$1, size: 18),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _providers[i].$2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 18 / 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Soft green banner with an icon, e.g. "Your FarmYerng account is protected."
class AuthNote extends StatelessWidget {
  const AuthNote(
    this.message, {
    super.key,
    this.icon = 'shield_small',
    this.success = false,
  });

  final String message;
  final String icon;

  /// Left-aligned variant with an 18px icon (success screen).
  final bool success;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      message,
      style: TextStyle(
        fontSize: success ? 13 : 12,
        height: (success ? 18 : 17) / (success ? 13 : 12),
        fontWeight: FontWeight.w600,
        color: AuthColors.heading,
      ),
    );
    return Container(
      padding: success
          ? const EdgeInsets.all(12)
          : const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AuthColors.soft,
        borderRadius: BorderRadius.circular(success ? 12 : 13),
      ),
      child: Row(
        mainAxisAlignment: success
            ? MainAxisAlignment.start
            : MainAxisAlignment.center,
        children: [
          AuthIcon(icon, size: success ? 18 : 15),
          SizedBox(width: success ? 9 : 7),
          if (success) Expanded(child: text) else Flexible(child: text),
        ],
      ),
    );
  }
}

/// "Not a customer? Switch account type".
class SwitchAccountType extends StatelessWidget {
  const SwitchAccountType({
    super.key,
    required this.onTap,
    this.prompt = 'Not a customer?',
  });

  final VoidCallback onTap;
  final String prompt;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              prompt,
              style: const TextStyle(
                fontSize: 13,
                height: 18 / 13,
                color: AuthColors.muted,
              ),
            ),
            const SizedBox(width: 5),
            const Text(
              'Switch account type',
              style: TextStyle(
                fontSize: 14,
                height: 20 / 14,
                fontWeight: FontWeight.w600,
                color: AuthColors.linkStrong,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small message for features that are designed but not built yet.
void showComingSoon(BuildContext context, String what) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$what is coming soon.')));
}

/// Checkbox + "Remember Me": keep the sign-in after the app closes.
class AuthRememberMe extends StatelessWidget {
  const AuthRememberMe({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: value,
      label: 'Remember Me',
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: value ? AuthColors.primary : Colors.white,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: value ? AuthColors.primary : AuthColors.border,
                  ),
                ),
                child: value
                    ? const Icon(Icons.check, size: 14, color: Colors.white)
                    : null,
              ),
              const SizedBox(width: 8),
              const Text(
                'Remember Me',
                style: TextStyle(
                  fontSize: 13,
                  height: 18 / 13,
                  fontWeight: FontWeight.w600,
                  color: AuthColors.body,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pink banner with an alert icon, e.g. "Phone number or password is
/// incorrect." (Figma "Auth / Error message").
class AuthErrorMessage extends StatelessWidget {
  const AuthErrorMessage(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AuthColors.errorSoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const AuthIcon('alert', size: 18),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontSize: 13,
                  height: 18 / 13,
                  fontWeight: FontWeight.w600,
                  color: AuthColors.errorText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
