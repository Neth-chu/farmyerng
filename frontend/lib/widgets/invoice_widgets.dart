import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/invoice.dart';
import '../theme/brand.dart';

/// The Figma "Seller" text styles the invoice screens use.
abstract final class InvoiceText {
  static const _base = TextStyle(color: SellerColors.text, letterSpacing: 0);
  static final page = _base.copyWith(
    fontSize: 35,
    height: 42 / 35,
    fontWeight: FontWeight.w700,
    letterSpacing: -1.2,
  );
  static final display = _base.copyWith(
    fontSize: 28,
    height: 34 / 28,
    fontWeight: FontWeight.w700,
  );
  static final title = _base.copyWith(
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w700,
  );
  static final heading = _base.copyWith(
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w700,
  );
  static final subhead = _base.copyWith(
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w600,
  );
  static final label = _base.copyWith(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
  );
  static final micro = _base.copyWith(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w600,
    color: SellerColors.greenText,
  );
  static final body = _base.copyWith(
    fontSize: 15,
    height: 22 / 15,
    color: SellerColors.muted,
  );
  static final caption = _base.copyWith(
    fontSize: 13,
    height: 18 / 13,
    color: SellerColors.muted,
  );
}

/// An SVG from assets/icons at its own size.
Widget invoiceIcon(String name, [double? size]) =>
    SvgPicture.asset('assets/icons/$name.svg', width: size, height: size);

/// The 35px title with a line under it.
class InvoiceTitle extends StatelessWidget {
  const InvoiceTitle(this.title, this.subtitle, {super.key});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      Semantics(
        header: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(title, style: InvoiceText.page),
        ),
      ),
      Text(subtitle, style: InvoiceText.body),
    ],
  );
}

/// White card with a thin border.
class InvoiceCard extends StatelessWidget {
  const InvoiceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;

  /// Added to the 1px border.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Brand.card,
      border: Border.all(color: SellerColors.border),
      borderRadius: BorderRadius.circular(17),
    ),
    child: child,
  );
}

const invoiceDivider = Divider(
  height: 1,
  thickness: 1,
  color: SellerColors.border,
);

/// PAID, PENDING, FAILED or REFUNDED.
class InvoiceBadge extends StatelessWidget {
  const InvoiceBadge(this.status, {super.key});

  final InvoiceStatus status;

  @override
  Widget build(BuildContext context) {
    final (icon, fill, text) = switch (status) {
      InvoiceStatus.paid => (
        'invoice_badge_paid',
        SellerColors.softGreen,
        SellerColors.greenText,
      ),
      InvoiceStatus.pending => (
        'invoice_badge_pending',
        SellerColors.accent,
        SellerColors.orangeText,
      ),
      InvoiceStatus.failed => (
        'invoice_badge_failed',
        SellerColors.softError,
        SellerColors.error,
      ),
      InvoiceStatus.refunded => (
        'notif_refund',
        SellerColors.neutral,
        SellerColors.text,
      ),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 5, 11, 5),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          invoiceIcon(icon, 14),
          Text(
            status.label.toUpperCase(),
            style: InvoiceText.micro.copyWith(color: text),
          ),
        ],
      ),
    );
  }
}

/// A grey label with its value on the right.
class InvoiceRow extends StatelessWidget {
  const InvoiceRow(this.label, this.value, {super.key}) : child = null;
  const InvoiceRow.widget(this.label, this.child, {super.key}) : value = '';

  final String label;
  final String value;
  final Widget? child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Row(
      crossAxisAlignment: child == null
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      spacing: 12,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: box.maxWidth * 0.5),
          child: Text(label, style: InvoiceText.caption),
        ),
        Expanded(
          child: child == null
              ? Text(value, textAlign: TextAlign.end, style: InvoiceText.label)
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: child,
                ),
        ),
      ],
    ),
  );
}

/// A filter or tab: green when [selected].
class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.padding = 16,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double padding;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: true,
    child: Material(
      color: selected ? SellerColors.softGreen : Brand.card,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? SellerColors.primary : SellerColors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: EdgeInsets.symmetric(horizontal: padding + 1),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              label,
              style: InvoiceText.label.copyWith(
                color: selected ? SellerColors.greenText : SellerColors.text,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The 54px buttons: green, or white with a border.
class InvoiceButton extends StatelessWidget {
  const InvoiceButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.primary = false,
    this.icon,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;

  /// Name of a 20px icon in assets/icons.
  final String? icon;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final color = primary ? Brand.card : SellerColors.greenText;
    return Semantics(
      button: true,
      enabled: onPressed != null && !loading,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: primary ? SellerColors.primary : Brand.card,
        shape: StadiumBorder(
          side: primary
              ? BorderSide.none
              : const BorderSide(color: SellerColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: loading ? null : onPressed,
          child: Container(
            height: 54,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: loading
                ? SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: color,
                    ),
                  )
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      spacing: 8,
                      children: [
                        if (icon != null) invoiceIcon(icon!),
                        Text(
                          label,
                          style: InvoiceText.subhead.copyWith(color: color),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// The cream page around the invoice screens.
class InvoicePage extends StatelessWidget {
  const InvoicePage({
    super.key,
    required this.child,
    this.bottom,
    this.extendBody = false,
  });

  final Widget child;
  final Widget? bottom;
  final bool extendBody;

  @override
  Widget build(BuildContext context) => Theme(
    data: designText(Theme.of(context)),
    child: Scaffold(
      backgroundColor: Brand.cream,
      extendBody: extendBody,
      bottomNavigationBar: bottom,
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// White sheet with a handle, as tall as its content.
Future<T?> showInvoiceSheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Brand.card,
      barrierColor: CheckoutColors.dim,
      constraints: const BoxConstraints(maxWidth: 600),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (context) => Theme(
        data: designText(Theme.of(context)),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            10,
            20,
            30 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: SellerColors.neutral,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              child,
            ],
          ),
        ),
      ),
    );

void showInvoiceMessage(BuildContext context, String text) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
