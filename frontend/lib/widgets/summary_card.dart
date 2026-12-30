import 'package:flutter/material.dart';

import '../theme/brand.dart';

/// "$8.00"
String dollars(double v) => '\$${v.toStringAsFixed(2)}';

/// The white card with label/value rows, a divider and a green total
/// (Figma "Order summary" and "Order details").
class SummaryCard extends StatelessWidget {
  const SummaryCard({
    super.key,
    required this.rows,
    required this.totalLabel,
    required this.total,
    this.gap = 11,
  });

  final List<(String, String)> rows;
  final String totalLabel;
  final double total;

  /// Space between rows: 11 in the order summary, 13 in order details.
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Brand.card,
        border: Border.all(color: SellerColors.border),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        children: [
          for (final (label, value) in rows) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    color: SellerColors.muted,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: SellerColors.text,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: gap),
          ],
          const Divider(height: 1, thickness: 1, color: Brand.divider),
          SizedBox(height: gap),
          Row(
            children: [
              Expanded(
                child: Text(
                  totalLabel,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: SellerColors.text,
                  ),
                ),
              ),
              Text(
                dollars(total),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: SellerColors.secondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Full-width green stadium button (Figma "Pay button", "Back to home").
class GreenButton extends StatelessWidget {
  const GreenButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.height = 52,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: SellerColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: SellerColors.primary,
          disabledForegroundColor: Colors.white,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: Fonts.inter,
            fontSize: 16,
            fontWeight: FontWeight.w700,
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
