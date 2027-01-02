import 'package:flutter/material.dart';

import '../../data/auth_api.dart';
import '../../widgets/auth/auth_controls.dart';
import '../../widgets/auth/auth_fields.dart';
import '../../widgets/auth/auth_flow.dart';
import '../../widgets/auth/auth_layout.dart';
import '../../widgets/auth/country_code_sheet.dart';
import '../choose_account_screen.dart';
import 'farmer_sign_in_screen.dart';
import 'otp_screen.dart';

/// Figma "Farmer · Auth 01 · Register": name, phone and password, then an
/// SMS code when the server asks for one.
class FarmerRegisterScreen extends StatefulWidget {
  const FarmerRegisterScreen({super.key});

  @override
  State<FarmerRegisterScreen> createState() => _FarmerRegisterScreenState();
}

class _FarmerRegisterScreenState extends State<FarmerRegisterScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  CallingCode _callingCode = CallingCode.cambodia;
  bool _showErrors = false;
  bool _loading = false;

  /// Messages from the server (e.g. number already registered).
  Map<String, String> _serverErrors = const {};

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _phone, _password, _confirm]) {
      c.addListener(() => setState(() {}));
    }
    _phone.addListener(() {
      if (_serverErrors.isNotEmpty) _serverErrors = const {};
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  String? get _nameError =>
      _name.text.trim().length < 2 ? 'Enter your full name.' : null;
  String? get _phoneError => PhoneField.isValid(_phone.text)
      ? _serverErrors['phone']
      : 'Enter a valid phone number.';
  String? get _passwordError => PasswordRules.isValid(_password.text)
      ? _serverErrors['password']
      : 'Password doesn’t meet the requirements.';
  String? get _confirmError =>
      _confirm.text != _password.text || _confirm.text.isEmpty
      ? 'Passwords don’t match.'
      : null;

  bool get _isComplete =>
      [_name, _phone, _password, _confirm].every((c) => c.text.isNotEmpty);

  Future<void> _pickCountry() async {
    final picked = await showCountryCodeSheet(context, _callingCode);
    if (picked != null) setState(() => _callingCode = picked);
  }

  Future<void> _submit() async {
    final valid = [
      _nameError,
      _phoneError,
      _passwordError,
      _confirmError,
    ].every((e) => e == null);
    if (!valid) {
      setState(() => _showErrors = true);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    try {
      final result = await AuthApi.instance.farmerRegister(
        name: _name.text.trim(),
        phone: _callingCode.international(_phone.text),
        password: _password.text,
      );
      if (!mounted) return;
      if (result.session case final session?) {
        await completeFarmerSignUp(context, session);
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => OtpScreen.verifyPhone(sent: result.sent),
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
      stage: 'FARMER · SIGN UP',
      title: 'Start Selling',
      guidance: 'Create a farmer account to sell your produce.',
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
              PhoneField(
                controller: _phone,
                callingCode: _callingCode,
                onPickCountry: _pickCountry,
                error: err(_phoneError),
              ),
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
              onSelected: (p) =>
                  showComingSoon(context, 'Farmer sign-up with $p'),
            ),
            const SizedBox(height: 10),
            AuthPrompt(
              prompt: 'Already have an account?',
              action: 'Sign In',
              onTap: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(
                  settings: const RouteSettings(
                    name: FarmerSignInScreen.routeName,
                  ),
                  builder: (_) => const FarmerSignInScreen(),
                ),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 5,
              children: [
                AuthLink(
                  'Terms of Service',
                  size: 11,
                  onTap: () => showComingSoon(context, 'Terms of Service'),
                ),
                const Text('·'),
                AuthLink(
                  'Privacy Policy',
                  size: 11,
                  onTap: () => showComingSoon(context, 'Privacy Policy'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SwitchAccountType(
              prompt: 'Not a farmer?',
              onTap: () => ChooseAccountTypeScreen.open(context),
            ),
          ],
        ),
      ],
    );
  }
}
