import 'package:flutter/material.dart';

import '../../data/auth_api.dart';
import '../../widgets/auth/auth_controls.dart';
import '../../widgets/auth/auth_fields.dart';
import '../../widgets/auth/auth_flow.dart';
import '../../widgets/auth/auth_layout.dart';
import '../../widgets/auth/telegram_sign_in.dart';
import '../choose_account_screen.dart';
import 'forgot_password_screen.dart';
import 'otp_screen.dart';
import 'register_screen.dart';

/// Figma "Auth 02 · Sign in".
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  static const routeName = '/sign-in';

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _remember = false;
  bool _loading = false;
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _emailError = EmailField.isValid(_email.text)
          ? null
          : 'Enter a valid email address.';
      _passwordError = _password.text.isEmpty ? 'Enter your password.' : null;
    });
    if (_emailError != null || _passwordError != null) return;

    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    try {
      final result = await AuthApi.instance.login(
        email: _email.text.trim(),
        password: _password.text,
      );
      if (mounted) await completeSignIn(context, result, remember: _remember);
    } on AuthApiException catch (e) {
      if (!mounted) return;
      if (e.error == 'email_not_verified') {
        showAuthMessage(context, e.message);
        _push(
          OtpScreen.verifyEmail(
            sent: CodeSent(
              email: e.email ?? _email.text.trim().toLowerCase(),
              resendIn: e.retryAfter ?? 60,
            ),
            remember: _remember,
          ),
        );
      } else if (e.fieldErrors.containsKey('email') && e.status == 422) {
        setState(() => _passwordError = 'Incorrect email or password.');
      } else {
        showAuthMessage(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _push(Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      stage: 'CUSTOMER · SIGN IN',
      title: 'Welcome Back!',
      guidance: 'Sign in to continue to your account.',
      children: [
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EmailField(
                controller: _email,
                error: _emailError,
                onChanged: (_) {
                  if (_emailError != null) setState(() => _emailError = null);
                },
              ),
              const SizedBox(height: 13),
              PasswordField(
                label: 'Password',
                hint: 'Enter your password',
                controller: _password,
                error: _passwordError,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                onChanged: (_) {
                  if (_passwordError != null) {
                    setState(() => _passwordError = null);
                  }
                },
              ),
              const SizedBox(height: 13),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  AuthRememberMe(
                    value: _remember,
                    onChanged: (v) => setState(() => _remember = v),
                  ),
                  AuthLink(
                    'Forgot Password?',
                    onTap: () => _push(
                      ForgotPasswordScreen(initialEmail: _email.text.trim()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 13),
              AuthPrimaryButton(
                label: 'Sign In',
                loading: _loading,
                onPressed: _submit,
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AuthOrDivider(),
            const SizedBox(height: 10),
            AuthSocialButtons(
              onSelected: (p) => switch (p) {
                'Google' => continueWithGoogle(context),
                'Telegram' => continueWithTelegram(context),
                _ => showComingSoon(context, 'Sign in with $p'),
              },
            ),
            const SizedBox(height: 10),
            AuthPrompt(
              prompt: 'Don’t have an account?',
              action: 'Create Account',
              onTap: () => _push(const RegisterScreen()),
            ),
            const SizedBox(height: 10),
            const AuthNote('Your FarmYerng account is protected.'),
            const SizedBox(height: 16),
            SwitchAccountType(
              onTap: () => ChooseAccountTypeScreen.open(context),
            ),
          ],
        ),
      ],
    );
  }
}
