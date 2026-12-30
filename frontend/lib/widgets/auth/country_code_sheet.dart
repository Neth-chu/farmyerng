import 'package:flutter/material.dart';

import '../../theme/brand.dart';
import 'auth_fields.dart';

/// Opens the country code picker; returns the chosen code, or null.
Future<CallingCode?> showCountryCodeSheet(
  BuildContext context,
  CallingCode selected,
) => showDialog<CallingCode>(
  context: context,
  builder: (_) => _CountryCodeSheet(selected: selected),
);

/// Figma "Auth sheet · Country code": Cambodia, Thailand or Vietnam.
class _CountryCodeSheet extends StatelessWidget {
  const _CountryCodeSheet({required this.selected});

  final CallingCode selected;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AuthColors.background,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: const BorderSide(color: AuthColors.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 374),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Image.asset(
                  'assets/images/crest.png',
                  width: 40,
                  height: 40,
                ),
              ),
              const SizedBox(height: 13),
              const Text(
                'Choose country code',
                style: TextStyle(
                  fontSize: 27,
                  height: 33 / 27,
                  fontWeight: FontWeight.w700,
                  color: AuthColors.heading,
                ),
              ),
              const SizedBox(height: 13),
              const Text(
                'Select the calling code for your phone number.',
                style: TextStyle(
                  fontSize: 14,
                  height: 21 / 14,
                  color: AuthColors.body,
                ),
              ),
              for (final c in CallingCode.all) ...[
                const SizedBox(height: 13),
                _CountryOption(
                  code: c,
                  selected: c.code == selected.code,
                  onTap: () => Navigator.of(context).pop(c),
                ),
              ],
              const SizedBox(height: 13),
              SizedBox(
                height: 56,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AuthColors.chip,
                    foregroundColor: AuthColors.heading,
                    side: const BorderSide(color: AuthColors.border),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontFamily: Fonts.inter,
                      fontSize: 15,
                      height: 20 / 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountryOption extends StatelessWidget {
  const _CountryOption({
    required this.code,
    required this.selected,
    required this.onTap,
  });

  final CallingCode code;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? AuthColors.soft : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AuthColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    code.country,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 19 / 14,
                      fontWeight: FontWeight.w600,
                      color: AuthColors.heading,
                    ),
                  ),
                ),
                Text(
                  '+${code.code}',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 19 / 13,
                    color: AuthColors.body,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
