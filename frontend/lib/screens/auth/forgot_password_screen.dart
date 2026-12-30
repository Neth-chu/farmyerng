import 'package:flutter/material.dart';

import '../../data/auth_api.dart';
import '../../widgets/auth/auth_controls.dart';
import '../../widgets/auth/auth_fields.dart';
import '../../widgets/auth/auth_flow.dart';
import '../../widgets/auth/auth_layout.dart';
import 'otp_screen.dart';

/// Figma "Auth 04 · Forgot password".
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  /// Pre-filled from the sign-in screen.
  final String initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final _email = TextEditingController(text: widget.initialEmail);
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!EmailField.isValid(_email.text)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    try {
      final sent = await AuthApi.instance.forgotPassword(_email.text.trim());
      if (!mounted) return;
      showAuthMessage(
        context,
        'If an account uses ${sent.email}, we’ve sent it a reset code.',
      );
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => OtpScreen.recovery(sent: sent)),
      );
    } on AuthApiException catch (e) {
      if (!mounted) return;
      if (e.retryAfter != null) {
        // A code was sent less than a minute ago: use that one.
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => OtpScreen.recovery(
              sent: CodeSent(
                email: _email.text.trim().toLowerCase(),
                resendIn: e.retryAfter!,
              ),
            ),
          ),
        );
        showAuthMessage(context, e.message);
      } else {
        setState(() => _error = e.fieldErrors['email'] ?? e.message);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      showBack: true,
      stage: 'CUSTOMER · RESET 1 OF 3',
      emblem: const AuthEmblem('key'),
      title: 'Forgot Password?',
      guidance:
          'Don’t worry! Enter your registered email address and we’ll send '
          'you a verification code.',
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EmailField(
              controller: _email,
              hint: 'Enter your registered email',
              error: _error,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _send(),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 13),
            AuthPrimaryButton(
              label: 'Send Verification Code',
              loading: _loading,
              onPressed: _send,
            ),
          ],
        ),
        AuthPrompt(
          prompt: 'Remember your password?',
          action: 'Back to Sign In',
          onTap: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }
}
