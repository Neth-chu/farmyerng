import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/brand.dart';
import 'auth_layout.dart';

const _fieldText = TextStyle(
  fontSize: 13,
  height: 18 / 13,
  color: AuthColors.label,
);
const _hintText = TextStyle(
  fontSize: 13,
  height: 18 / 13,
  color: AuthColors.body,
);

/// Label + white rounded surface + leading icon, matching the Figma fields.
class AuthField extends StatefulWidget {
  const AuthField({
    super.key,
    required this.label,
    required this.hint,
    required this.icon,
    required this.controller,
    this.prefix,
    this.trailing,
    this.obscure = false,
    this.keyboardType,
    this.inputFormatters,
    this.textInputAction = TextInputAction.next,
    this.autofillHints,
    this.onChanged,
    this.onSubmitted,
    this.error,
    this.large = false,
  });

  final String label;
  final String hint;
  final String icon;
  final TextEditingController controller;

  /// Shown between the icon and the input (country code).
  final Widget? prefix;
  final Widget? trailing;
  final bool obscure;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Red outline plus this message underneath; an empty string only
  /// highlights the field (the message is shown elsewhere).
  final String? error;

  /// Taller 58px variant with 14px text (Full Name).
  final bool large;

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasError = widget.error != null;
    final borderColor = hasError
        ? AuthColors.error
        : _focus.hasFocus
        ? AuthColors.primary
        : AuthColors.border;
    final textStyle = widget.large
        ? _fieldText.copyWith(fontSize: 14, height: 19 / 14)
        : _fieldText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: const TextStyle(
            fontSize: 13,
            height: 18 / 13,
            fontWeight: FontWeight.w600,
            color: AuthColors.label,
          ),
        ),
        SizedBox(height: widget.large ? 7 : 5),
        GestureDetector(
          onTap: _focus.requestFocus,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: widget.large ? 58 : 51,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                AuthIcon(widget.icon, size: 18),
                const SizedBox(width: 10),
                if (widget.prefix != null) ...[
                  widget.prefix!,
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: TextField(
                    controller: widget.controller,
                    focusNode: _focus,
                    obscureText: widget.obscure,
                    keyboardType: widget.keyboardType,
                    inputFormatters: widget.inputFormatters,
                    textInputAction: widget.textInputAction,
                    autofillHints: widget.autofillHints,
                    onChanged: widget.onChanged,
                    onSubmitted: widget.onSubmitted,
                    style: textStyle,
                    cursorColor: AuthColors.primary,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: widget.hint,
                      hintStyle: widget.large
                          ? _hintText.copyWith(fontSize: 14, height: 19 / 14)
                          : _hintText,
                    ),
                  ),
                ),
                if (widget.trailing != null) ...[
                  const SizedBox(width: 10),
                  widget.trailing!,
                ],
              ],
            ),
          ),
        ),
        if (hasError && widget.error!.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            widget.error!,
            style: const TextStyle(
              fontSize: 12,
              height: 16 / 12,
              color: AuthColors.error,
            ),
          ),
        ],
      ],
    );
  }
}

/// Email address field.
class EmailField extends StatelessWidget {
  const EmailField({
    super.key,
    required this.controller,
    this.hint = 'Enter your email address',
    this.error,
    this.onChanged,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final String? error;
  final ValueChanged<String>? onChanged;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;

  /// Loose check; the server does the strict one.
  static bool isValid(String email) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(email.trim());

  @override
  Widget build(BuildContext context) {
    return AuthField(
      label: 'Email Address',
      hint: hint,
      icon: 'mail',
      controller: controller,
      error: error,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: textInputAction,
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.email],
      inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
    );
  }
}

/// A calling code offered by the country picker.
class CallingCode {
  const CallingCode(this.country, this.code);

  final String country;

  /// Digits after the +, e.g. "855".
  final String code;

  static const cambodia = CallingCode('Cambodia', '855');
  static const all = [
    cambodia,
    CallingCode('Thailand', '66'),
    CallingCode('Vietnam', '84'),
  ];

  /// "+855" plus the local number without its leading 0, e.g. 012 345 678 →
  /// +85512345678.
  String international(String local) =>
      '+$code${local.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp('^0+'), '')}';
}

/// Phone number with a "+855 ⌄" country selector before the input.
class PhoneField extends StatelessWidget {
  const PhoneField({
    super.key,
    required this.controller,
    required this.callingCode,
    required this.onPickCountry,
    this.error,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final CallingCode callingCode;
  final VoidCallback onPickCountry;
  final String? error;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// 7 to 11 digits, ignoring a leading 0.
  static bool isValid(String local) => RegExp(r'^\d{7,11}$').hasMatch(
    local.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp('^0+'), ''),
  );

  @override
  Widget build(BuildContext context) {
    return AuthField(
      label: 'Phone Number',
      hint: 'Enter your phone number',
      icon: 'phone',
      controller: controller,
      error: error,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      keyboardType: TextInputType.phone,
      autofillHints: const [AutofillHints.telephoneNumberNational],
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[\d ]')),
        LengthLimitingTextInputFormatter(14),
      ],
      prefix: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            label: 'Country code +${callingCode.code}',
            excludeSemantics: true,
            child: InkWell(
              onTap: onPickCountry,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '+${callingCode.code}',
                      style: _fieldText.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 4),
                    const AuthIcon('down', size: 12),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(width: 1, height: 22, color: AuthColors.border),
        ],
      ),
    );
  }
}

/// Password field with the eye toggle.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    this.error,
    this.onChanged,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.newPassword = false,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final String? error;
  final ValueChanged<String>? onChanged;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final bool newPassword;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return AuthField(
      label: widget.label,
      hint: widget.hint,
      icon: 'lock',
      controller: widget.controller,
      obscure: _hidden,
      error: widget.error,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      textInputAction: widget.textInputAction,
      keyboardType: TextInputType.visiblePassword,
      autofillHints: [
        widget.newPassword ? AutofillHints.newPassword : AutofillHints.password,
      ],
      trailing: Semantics(
        button: true,
        label: _hidden ? 'Show password' : 'Hide password',
        child: InkWell(
          onTap: () => setState(() => _hidden = !_hidden),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: AuthIcon(
              'eye',
              size: 19,
              color: _hidden ? null : AuthColors.primary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Password rules from the design, shared by register and reset.
abstract final class PasswordRules {
  static bool minLength(String p) => p.length >= 8;
  static bool upper(String p) => p.contains(RegExp('[A-Z]'));
  static bool lower(String p) => p.contains(RegExp('[a-z]'));
  static bool number(String p) => p.contains(RegExp('[0-9]'));
  static bool special(String p) => p.contains(RegExp(r'[^A-Za-z0-9]'));

  /// Required rules (special characters are only recommended).
  static bool isValid(String p) =>
      minLength(p) && upper(p) && lower(p) && number(p);

  /// 0–4, one point per rule met (special counts as a bonus).
  static int score(String p) {
    if (p.isEmpty) return 0;
    final met = [
      minLength(p),
      upper(p) && lower(p),
      number(p),
      special(p),
    ].where((m) => m).length;
    return met.clamp(1, 4);
  }
}

/// Four-segment strength bar with the guidance line underneath.
class PasswordStrength extends StatelessWidget {
  const PasswordStrength({super.key, required this.password});

  final String password;

  static const _colors = [
    AuthColors.error,
    Brand.gold,
    Color(0xFF6E9F3C),
    AuthColors.primary,
  ];

  @override
  Widget build(BuildContext context) {
    final score = PasswordRules.score(password);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              if (i > 0) const SizedBox(width: 5),
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 4,
                  decoration: BoxDecoration(
                    color: i < score ? _colors[score - 1] : AuthColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 5),
        const Text(
          'Use 8+ characters, uppercase, lowercase and a number.',
          style: TextStyle(
            fontSize: 11,
            height: 15 / 11,
            color: AuthColors.body,
          ),
        ),
      ],
    );
  }
}

/// Six digit boxes backed by one hidden text field.
class OtpInput extends StatefulWidget {
  const OtpInput({
    super.key,
    required this.controller,
    this.onCompleted,
    this.hasError = false,
  });

  final TextEditingController controller;
  final ValueChanged<String>? onCompleted;

  /// Red borders after a wrong code.
  final bool hasError;

  @override
  State<OtpInput> createState() => _OtpInputState();
}

class _OtpInputState extends State<OtpInput> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    _focus.addListener(_changed);
  }

  void _changed() {
    setState(() {});
    final code = widget.controller.text;
    if (code.length == 6) widget.onCompleted?.call(code);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final code = widget.controller.text;
    final active = code.length.clamp(0, 5);
    return Semantics(
      label: 'Verification code',
      textField: true,
      child: GestureDetector(
        onTap: _focus.requestFocus,
        child: Stack(
          children: [
            // Invisible input that receives the digits and SMS autofill.
            Positioned.fill(
              child: Opacity(
                opacity: 0,
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  showCursor: false,
                  enableInteractiveSelection: false,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                for (var i = 0; i < 6; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 59,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: widget.hasError
                              ? AuthColors.error
                              : _focus.hasFocus && i == active
                              ? AuthColors.primary
                              : AuthColors.border,
                          width: _focus.hasFocus && i == active ? 2 : 1,
                        ),
                      ),
                      child: Text(
                        i < code.length ? code[i] : '–',
                        style: TextStyle(
                          fontSize: 23,
                          height: 27 / 23,
                          fontWeight: FontWeight.w700,
                          color: i < code.length
                              ? AuthColors.heading
                              : AuthColors.body,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
