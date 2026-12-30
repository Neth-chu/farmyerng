import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../data/auth_api.dart';
import '../../theme/brand.dart';
import '../../widgets/auth/auth_controls.dart';
import '../../widgets/auth/auth_fields.dart';
import '../../widgets/auth/auth_flow.dart';
import '../../widgets/auth/auth_layout.dart';
import 'reset_success_screen.dart';

/// Figma "Auth 06 · Set new password".
class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({
    super.key,
    required this.email,
    required this.resetToken,
  });

  final String email;

  /// From verify-reset-otp; valid for 10 minutes.
  final String resetToken;

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _showErrors = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _password.addListener(() => setState(() {}));
    _confirm.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _reset() async {
    final valid =
        PasswordRules.isValid(_password.text) &&
        _confirm.text == _password.text;
    if (!valid) {
      setState(() => _showErrors = true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    try {
      await AuthApi.instance.resetPassword(
        email: widget.email,
        resetToken: widget.resetToken,
        password: _password.text,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const ResetSuccessScreen()),
      );
    } on AuthApiException catch (e) {
      if (!mounted) return;
      showAuthMessage(context, e.fieldErrors['password'] ?? e.message);
      if (e.error == 'reset_token_invalid') Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _password.text;
    return AuthScaffold(
      showBack: true,
      stage: 'CUSTOMER · RESET 3 OF 3',
      emblem: const AuthEmblem('lock_large'),
      title: 'Create New Password',
      guidance:
          'Your new password must be different from previously used passwords.',
      children: [
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PasswordField(
                label: 'New Password',
                hint: 'Enter new password',
                controller: _password,
                newPassword: true,
                error: _showErrors && !PasswordRules.isValid(p)
                    ? 'Password doesn’t meet the requirements.'
                    : null,
              ),
              const SizedBox(height: 13),
              PasswordStrength(password: p),
              const SizedBox(height: 13),
              PasswordField(
                label: 'Confirm New Password',
                hint: 'Re-enter new password',
                controller: _confirm,
                newPassword: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _reset(),
                error: _showErrors && _confirm.text != p
                    ? 'Passwords don’t match.'
                    : null,
              ),
              const SizedBox(height: 13),
              _Requirements(password: p),
              const SizedBox(height: 13),
              AuthPrimaryButton(
                label: 'Reset Password',
                loading: _loading,
                onPressed: p.isNotEmpty && _confirm.text.isNotEmpty
                    ? _reset
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Requirements extends StatelessWidget {
  const _Requirements({required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    final rules = [
      ('Minimum 8 characters', PasswordRules.minLength(password)),
      ('At least one uppercase letter', PasswordRules.upper(password)),
      ('At least one lowercase letter', PasswordRules.lower(password)),
      ('At least one number', PasswordRules.number(password)),
      ('Special character recommended', PasswordRules.special(password)),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AuthColors.chip,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Password requirements',
            style: TextStyle(
              fontSize: 13,
              height: 18 / 13,
              fontWeight: FontWeight.w700,
              color: AuthColors.heading,
            ),
          ),
          for (final (label, met) in rules) ...[
            const SizedBox(height: 7),
            Row(
              children: [
                SvgPicture.asset(
                  'assets/icons/rule_dot.svg',
                  width: 6,
                  height: 6,
                  colorFilter: met
                      ? const ColorFilter.mode(
                          AuthColors.primary,
                          BlendMode.srcIn,
                        )
                      : null,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      height: 16 / 12,
                      fontWeight: met ? FontWeight.w600 : FontWeight.w400,
                      color: met ? AuthColors.primary : AuthColors.body,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
