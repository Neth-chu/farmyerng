import 'package:flutter/material.dart';

import '../../data/auth_api.dart';
import '../../widgets/auth/auth_controls.dart';
import '../../widgets/auth/auth_fields.dart';
import '../../widgets/auth/auth_flow.dart';
import '../../widgets/auth/auth_layout.dart';
import '../../widgets/auth/country_code_sheet.dart';
import '../choose_account_screen.dart';
import 'farmer_register_screen.dart';
import 'otp_screen.dart';
import 'wrong_account_type_screen.dart';

/// Figma "Farmer · Auth 02 · Sign in": phone number and password.
class FarmerSignInScreen extends StatefulWidget {
  const FarmerSignInScreen({super.key});

  static const routeName = '/farmer/sign-in';

  @override
  State<FarmerSignInScreen> createState() => _FarmerSignInScreenState();
}

class _FarmerSignInScreenState extends State<FarmerSignInScreen> {
  final _phone = TextEditingController();
  final _password = TextEditingController();
  CallingCode _callingCode = CallingCode.cambodia;
  bool _remember = false;
  bool _loading = false;
  String? _phoneError;
  String? _passwordError;

  /// Server answer for a wrong number or password, shown as a banner.
  String? _signInError;

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  void _clearErrors() {
    if (_phoneError != null || _passwordError != null || _signInError != null) {
      setState(() => _phoneError = _passwordError = _signInError = null);
    }
  }

  Future<void> _submit() async {
    setState(() {
      _signInError = null;
      _phoneError = PhoneField.isValid(_phone.text)
          ? null
          : 'Enter a valid phone number.';
      _passwordError = _password.text.isEmpty ? 'Enter your password.' : null;
    });
    if (_phoneError != null || _passwordError != null) return;

    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    try {
      final result = await AuthApi.instance.farmerLogin(
        phone: _callingCode.international(_phone.text),
        password: _password.text,
      );
      if (mounted) await completeSignIn(context, result, remember: _remember);
    } on AuthApiException catch (e) {
      if (!mounted) return;
      if (e.error == 'phone_not_verified') {
        showAuthMessage(context, e.message);
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => OtpScreen.verifyPhone(
              sent: CodeSent.phone(
                phone: e.phone ?? _callingCode.international(_phone.text),
                resendIn: e.retryAfter ?? 60,
              ),
              remember: _remember,
            ),
          ),
        );
      } else if (e.error == 'wrong_account_type') {
        final useAnother = await Navigator.of(context).push<bool>(
          MaterialPageRoute(builder: (_) => const WrongAccountTypeScreen()),
        );
        if (useAnother == true && mounted) {
          _phone.clear();
          _password.clear();
        }
      } else if (e.status == 422 && e.fieldErrors.containsKey('phone')) {
        setState(() => _signInError = e.fieldErrors['phone']);
      } else {
        showAuthMessage(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickCountry() async {
    final picked = await showCountryCodeSheet(context, _callingCode);
    if (picked != null) setState(() => _callingCode = picked);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      stage: 'FARMER · SIGN IN',
      title: 'Welcome, Farmer!',
      guidance: 'Sign in to manage your farm business.',
      children: [
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PhoneField(
                controller: _phone,
                callingCode: _callingCode,
                onPickCountry: _pickCountry,
                error: _phoneError,
                onChanged: (_) => _clearErrors(),
              ),
              const SizedBox(height: 13),
              PasswordField(
                label: 'Password',
                hint: 'Enter your password',
                controller: _password,
                // The banner below carries the message for a failed sign-in.
                error: _passwordError ?? (_signInError == null ? null : ''),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                onChanged: (_) => _clearErrors(),
              ),
              if (_signInError != null) ...[
                const SizedBox(height: 13),
                AuthErrorMessage(_signInError!),
              ],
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
                    onTap: () =>
                        showComingSoon(context, 'Farmer password reset'),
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
              onSelected: (p) =>
                  showComingSoon(context, 'Farmer sign-in with $p'),
            ),
            const SizedBox(height: 10),
            AuthPrompt(
              prompt: 'Don’t have an account?',
              action: 'Create Account',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const FarmerRegisterScreen(),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const AuthNote('Your FarmYerng account is protected.'),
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
