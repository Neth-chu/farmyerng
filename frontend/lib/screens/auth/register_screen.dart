import 'package:flutter/material.dart';

import '../../data/auth_api.dart';
import '../../theme/brand.dart';
import '../../widgets/auth/auth_controls.dart';
import '../../widgets/auth/auth_fields.dart';
import '../../widgets/auth/auth_flow.dart';
import '../../widgets/auth/auth_layout.dart';
import '../../widgets/auth/telegram_sign_in.dart';
import '../choose_account_screen.dart';
import 'otp_screen.dart';
import 'sign_in_screen.dart';

/// Figma "Auth 01 · Register".
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _showErrors = false;
  bool _acceptedTerms = false;
  bool _loading = false;

  /// Messages from the server (e.g. email already registered).
  Map<String, String> _serverErrors = const {};

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _email, _password, _confirm]) {
      c.addListener(() => setState(() {}));
    }
    _email.addListener(() {
      if (_serverErrors.isNotEmpty) _serverErrors = const {};
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  String? get _nameError =>
      _name.text.trim().length < 2 ? 'Enter your full name.' : null;
  String? get _emailError => EmailField.isValid(_email.text)
      ? _serverErrors['email']
      : 'Enter a valid email address.';
  String? get _passwordError => PasswordRules.isValid(_password.text)
      ? _serverErrors['password']
      : 'Password doesn’t meet the requirements.';
  String? get _confirmError =>
      _confirm.text != _password.text || _confirm.text.isEmpty
      ? 'Passwords don’t match.'
      : null;

  bool get _isComplete =>
      _name.text.isNotEmpty &&
      _email.text.isNotEmpty &&
      _password.text.isNotEmpty &&
      _confirm.text.isNotEmpty;

  Future<void> _submit() async {
    final valid = [
      _nameError,
      _emailError,
      _passwordError,
      _confirmError,
    ].every((e) => e == null);
    if (!valid || !_acceptedTerms) {
      setState(() => _showErrors = true);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    try {
      final result = await AuthApi.instance.register(
        name: _name.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
      );
      if (!mounted) return;
      if (result.session case final session?) {
        await completeSignIn(context, session);
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => OtpScreen.verifyEmail(sent: result.sent),
        ),
      );
    } on AuthApiException catch (e) {
      if (!mounted) return;
      if (e.fieldErrors.isNotEmpty) {
        setState(() {
          _serverErrors = e.fieldErrors;
          _showErrors = true;
        });
      } else {
        showAuthMessage(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String? err(String? e) => _showErrors ? e : null;
    return AuthScaffold(
      stage: 'CUSTOMER · SIGN UP',
      title: 'Create Your Account',
      guidance: 'Sign up to get started and enjoy all features.',
      headerGap: 9,
      children: [
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthField(
                label: 'Full Name',
                hint: 'Enter your full name',
                icon: 'person',
                controller: _name,
                large: true,
                error: err(_nameError),
                keyboardType: TextInputType.name,
                autofillHints: const [AutofillHints.name],
              ),
              const SizedBox(height: 8),
              EmailField(controller: _email, error: err(_emailError)),
              const SizedBox(height: 8),
              PasswordField(
                label: 'Password',
                hint: 'Create your password',
                controller: _password,
                error: err(_passwordError),
                newPassword: true,
              ),
              const SizedBox(height: 8),
              PasswordStrength(password: _password.text),
              const SizedBox(height: 8),
              PasswordField(
                label: 'Confirm Password',
                hint: 'Confirm your password',
                controller: _confirm,
                error: err(_confirmError),
                newPassword: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 8),
              _TermsCheckbox(
                value: _acceptedTerms,
                showError: _showErrors && !_acceptedTerms,
                onChanged: (v) => setState(() => _acceptedTerms = v),
              ),
              const SizedBox(height: 8),
              AuthPrimaryButton(
                label: 'Create Account',
                loading: _loading,
                onPressed: _isComplete ? _submit : null,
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
                _ => showComingSoon(context, 'Sign up with $p'),
              },
            ),
            const SizedBox(height: 10),
            AuthPrompt(
              prompt: 'Already have an account?',
              action: 'Sign In',
              onTap: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(
                  settings: const RouteSettings(name: SignInScreen.routeName),
                  builder: (_) => const SignInScreen(),
                ),
              ),
            ),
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

/// "I agree to the Terms of Service and Privacy Policy" (required).
class _TermsCheckbox extends StatelessWidget {
  const _TermsCheckbox({
    required this.value,
    required this.showError,
    required this.onChanged,
  });

  final bool value;
  final bool showError;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    const text = TextStyle(
      fontSize: 12,
      height: 17 / 12,
      color: AuthColors.body,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Semantics(
              checked: value,
              label: 'I agree to the Terms of Service and Privacy Policy',
              child: InkWell(
                onTap: () => onChanged(!value),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: value ? AuthColors.primary : Colors.white,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: value
                            ? AuthColors.primary
                            : showError
                            ? AuthColors.error
                            : AuthColors.border,
                      ),
                    ),
                    child: value
                        ? const Icon(Icons.check, size: 14, color: Colors.white)
                        : null,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('I agree to the ', style: text),
                  AuthLink(
                    'Terms of Service',
                    size: 12,
                    onTap: () => showComingSoon(context, 'Terms of Service'),
                  ),
                  const Text(' and ', style: text),
                  AuthLink(
                    'Privacy Policy',
                    size: 12,
                    onTap: () => showComingSoon(context, 'Privacy Policy'),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (showError)
          const Padding(
            padding: EdgeInsets.only(left: 6),
            child: Text(
              'Please accept the terms to continue.',
              style: TextStyle(
                fontSize: 12,
                height: 16 / 12,
                color: AuthColors.error,
              ),
            ),
          ),
      ],
    );
  }
}
