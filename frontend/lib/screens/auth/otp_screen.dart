import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/auth_api.dart';
import '../../data/auth_session.dart';
import '../../theme/brand.dart';
import '../../widgets/auth/auth_controls.dart';
import '../../widgets/auth/auth_fields.dart';
import '../../widgets/auth/auth_flow.dart';
import '../../widgets/auth/auth_layout.dart';
import '../../widgets/auth/telegram_sign_in.dart' show LinkLauncher;
import 'farmer_registration_success_screen.dart';
import 'new_password_screen.dart';

/// Figma "Auth 03 · Registration OTP" and "Auth 05 · Recovery OTP", for a
/// six-digit code sent by email, and "Farmer · Auth 03 · Registration OTP"
/// for one sent by SMS.
class OtpScreen extends StatefulWidget {
  const OtpScreen.verifyEmail({
    super.key,
    required this.sent,
    this.remember = true,
  }) : purpose = CodePurpose.verifyEmail;

  /// A new farmer's phone number; [sent] comes from [CodeSent.phone].
  const OtpScreen.verifyPhone({
    super.key,
    required this.sent,
    this.remember = true,
  }) : purpose = CodePurpose.verifyPhone;

  const OtpScreen.recovery({super.key, required this.sent})
    : purpose = CodePurpose.resetPassword,
      remember = false;

  /// Opens the Telegram bot link; replaced in tests.
  static LinkLauncher openLink = (url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);

  final CodeSent sent;
  final CodePurpose purpose;

  /// Keep the session after verifying (sign-up flow).
  final bool remember;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _code = TextEditingController();
  Timer? _timer;
  late DateTime _resendAt;
  late DateTime _expiresAt;
  bool _verifying = false;
  bool _resending = false;
  bool _openingTelegram = false;
  String? _error;
  String? _notice;

  /// Locked or expired: only a new code helps.
  bool _needsNewCode = false;

  bool get _recovery => widget.purpose == CodePurpose.resetPassword;
  bool get _byPhone => widget.purpose == CodePurpose.verifyPhone;

  @override
  void initState() {
    super.initState();
    _code.addListener(() {
      if (_error != null && _code.text.isNotEmpty && !_needsNewCode) {
        setState(() => _error = null);
      } else {
        setState(() {});
      }
    });
    _startTimers(widget.sent.resendIn, widget.sent.expiresIn);
  }

  void _startTimers(int resendIn, int expiresIn) {
    final now = clock.now();
    _resendAt = now.add(Duration(seconds: resendIn));
    _expiresAt = now.add(Duration(seconds: expiresIn));
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_secondsLeft(_expiresAt) == 0 && !_needsNewCode) {
          _needsNewCode = true;
          _error = 'This code has expired. Request a new one.';
        }
      });
    });
  }

  int _secondsLeft(DateTime at) {
    final ms = at.difference(clock.now()).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

  String _clock(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  /// "d***@gmail.com", or "+855 ** *** 678" for a phone.
  String get _masked {
    final phone = widget.sent.phone;
    if (phone != null) {
      final code = CallingCode.all
          .map((c) => '+${c.code}')
          .firstWhere(phone.startsWith, orElse: () => phone.substring(0, 4));
      final last = phone.length > 3 ? phone.substring(phone.length - 3) : '';
      return '$code ** *** $last';
    }
    final email = widget.sent.email;
    final at = email.indexOf('@');
    if (at <= 1) return email;
    return '${email[0]}${'*' * (at - 1).clamp(1, 6)}${email.substring(at)}';
  }

  Future<void> _verify() async {
    if (_verifying || _code.text.length != 6 || _needsNewCode) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _verifying = true;
      _error = null;
      _notice = null;
    });
    final email = widget.sent.email;
    try {
      if (_recovery) {
        final resetToken = await AuthApi.instance.verifyResetCode(
          email,
          _code.text,
        );
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) =>
                NewPasswordScreen(email: email, resetToken: resetToken),
          ),
        );
      } else if (_byPhone) {
        final result = await AuthApi.instance.farmerVerifyPhone(
          widget.sent.phone!,
          _code.text,
        );
        if (!mounted) return;
        final navigator = Navigator.of(context);
        await AuthSession.instance.signIn(
          token: result.token,
          user: result.user,
          remember: widget.remember,
        );
        navigator.pushAndRemoveUntil(
          MaterialPageRoute<void>(
            builder: (_) => const FarmerRegistrationSuccessScreen(),
          ),
          (_) => false,
        );
      } else {
        final result = await AuthApi.instance.verifyEmail(email, _code.text);
        if (mounted) {
          await completeSignIn(context, result, remember: widget.remember);
        }
      }
    } on AuthApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _needsNewCode = const {
          'otp_locked',
          'otp_expired',
          'otp_invalid',
        }.contains(e.error);
        _code.clear();
      });
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _resending = true;
      _error = null;
      _notice = null;
    });
    try {
      final sent = _byPhone
          ? await AuthApi.instance.farmerResendCode(widget.sent.phone!)
          : await AuthApi.instance.resendCode(
              widget.sent.email,
              widget.purpose,
            );
      if (!mounted) return;
      setState(() {
        _needsNewCode = false;
        _code.clear();
        _notice = 'We sent a new code to $_masked.';
        _startTimers(sent.resendIn, sent.expiresIn);
      });
    } on AuthApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        if (e.retryAfter != null) {
          _resendAt = clock.now().add(Duration(seconds: e.retryAfter!));
        }
      });
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  /// Opens the bot, which asks for the farmer's number and sends the code.
  Future<void> _codeOnTelegram() async {
    setState(() {
      _openingTelegram = true;
      _error = null;
      _notice = null;
    });
    try {
      final url = await AuthApi.instance.farmerTelegramCodeLink(
        widget.sent.phone!,
      );
      final opened = await OtpScreen.openLink(url);
      if (!mounted) return;
      setState(() {
        if (opened) {
          _notice =
              'In Telegram, tap Start, then “Share my phone number”. '
              'The bot sends your code.';
        } else {
          _error = 'Could not open Telegram. Install it, or use the SMS code.';
        }
      });
    } on AuthApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _openingTelegram = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _recovery;
    final p = _byPhone;
    final resendIn = _secondsLeft(_resendAt);
    final expiresIn = _secondsLeft(_expiresAt);
    return AuthScaffold(
      showBack: true,
      stage: p
          ? 'FARMER · STEP 2 OF 2'
          : r
          ? 'CUSTOMER · RESET 2 OF 3'
          : 'CUSTOMER · STEP 2 OF 2',
      emblem: AuthEmblem(r ? 'shield' : 'message'),
      title: p
          ? 'Verify Your Phone Number'
          : r
          ? 'Enter Verification Code'
          : 'Verify Your Email',
      titleSize: 32,
      guidance: p
          ? 'We’ve sent a 6-digit verification code to your phone number.'
          : r
          ? 'Enter the 6-digit code we sent to your email to reset your password.'
          : 'We’ve sent a 6-digit verification code to your email address.',
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              decoration: BoxDecoration(
                color: AuthColors.soft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  AuthIcon(p ? 'phone' : 'mail', size: 16),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      _masked,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 20 / 14,
                        fontWeight: FontWeight.w700,
                        color: AuthColors.heading,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 13),
            OtpInput(
              controller: _code,
              hasError: _error != null,
              onCompleted: (_) => _verify(),
            ),
            const SizedBox(height: 10),
            _StatusLine(
              error: _error,
              notice: _notice,
              expiresIn: _needsNewCode ? null : expiresIn,
              clock: _clock,
            ),
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (resendIn > 0)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AuthIcon('clock', size: 15),
                      const SizedBox(width: 6),
                      Text(
                        'Resend in ${_clock(resendIn)}',
                        style: const TextStyle(
                          fontSize: 12,
                          height: 18 / 12,
                          fontWeight: FontWeight.w600,
                          color: AuthColors.body,
                        ),
                      ),
                    ],
                  )
                else if (_resending)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 5),
                    child: SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AuthColors.primary,
                      ),
                    ),
                  )
                else
                  AuthLink('Resend code', onTap: _resend),
                AuthLink(
                  p ? 'Change Phone Number' : 'Change Email',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
            const SizedBox(height: 13),
            AuthPrimaryButton(
              label: r ? 'Verify Code' : 'Verify & Continue',
              loading: _verifying,
              onPressed: _code.text.length == 6 && !_needsNewCode
                  ? _verify
                  : null,
            ),
            if (p) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 47,
                child: OutlinedButton(
                  onPressed: _openingTelegram ? null : _codeOnTelegram,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AuthColors.label,
                    side: const BorderSide(color: AuthColors.border),
                    shape: const StadiumBorder(),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_openingTelegram)
                        const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AuthColors.primary,
                          ),
                        )
                      else
                        const AuthIcon('telegram', size: 18),
                      const SizedBox(width: 8),
                      const Flexible(
                        child: Text(
                          'Get code on Telegram',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            height: 20 / 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
        const AuthNote('Never share your verification code.'),
      ],
    );
  }
}

/// Error, success notice, or the expiry countdown under the code boxes.
class _StatusLine extends StatelessWidget {
  const _StatusLine({
    required this.error,
    required this.notice,
    required this.expiresIn,
    required this.clock,
  });

  final String? error;
  final String? notice;
  final int? expiresIn;
  final String Function(int) clock;

  @override
  Widget build(BuildContext context) {
    final (text, color) = switch ((error, notice)) {
      (final String e, _) => (e, AuthColors.error),
      (_, final String n) => (n, AuthColors.primary),
      _ when expiresIn != null => (
        'Code expires in ${clock(expiresIn!)}',
        AuthColors.body,
      ),
      _ => ('', AuthColors.body),
    };
    return Semantics(
      liveRegion: true,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          height: 17 / 12,
          fontWeight: error != null || notice != null
              ? FontWeight.w600
              : FontWeight.w400,
          color: color,
        ),
      ),
    );
  }
}
