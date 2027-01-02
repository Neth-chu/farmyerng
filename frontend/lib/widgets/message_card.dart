import 'package:flutter/material.dart';

import '../theme/brand.dart';
import 'summary_card.dart';

/// Signed out, empty or failed: an emoji, a title, a line and a button.
class MessageCard extends StatelessWidget {
  const MessageCard({
    super.key,
    required this.emoji,
    required this.title,
    required this.text,
    this.action,
    this.onAction,
  });

  final String emoji;
  final String title;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
      decoration: BoxDecoration(
        color: Brand.card,
        border: Border.all(color: SellerColors.border),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 48)),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: SellerColors.text,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: SellerColors.muted),
          ),
          if (action != null && onAction != null) ...[
            const SizedBox(height: 20),
            GreenButton(label: action!, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}
