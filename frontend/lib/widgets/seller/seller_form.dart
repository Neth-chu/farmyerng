import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../theme/brand.dart';

/// Text styles of the Figma "Seller" type scale.
abstract final class SellerText {
  static const title = TextStyle(
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w700,
    color: SellerColors.text,
  );
  static const heading = TextStyle(
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w700,
    color: SellerColors.text,
  );
  static const subhead = TextStyle(
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w600,
    color: SellerColors.text,
  );
  static const body = TextStyle(
    fontSize: 15,
    height: 22 / 15,
    color: SellerColors.text,
  );
  static const label = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
    color: SellerColors.text,
  );
  static const caption = TextStyle(
    fontSize: 13,
    height: 18 / 13,
    color: SellerColors.muted,
  );
  static const micro = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w600,
    color: SellerColors.muted,
  );
}

/// Back button and screen title (Figma "Top bar").
class SellerTopBar extends StatelessWidget {
  const SellerTopBar({super.key, required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Back',
            excludeSemantics: true,
            child: Material(
              color: SellerColors.card,
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: SellerColors.border),
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onBack,
                child: SizedBox.square(
                  dimension: 44,
                  child: Center(
                    child: SvgPicture.asset('assets/icons/upload_back.svg'),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: SellerText.title)),
        ],
      ),
    );
  }
}

/// White card with a bold title: one numbered step of a seller form.
class SellerSection extends StatelessWidget {
  const SellerSection({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: SellerColors.card,
        border: Border.all(color: SellerColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: SellerText.heading),
            for (final child in children) ...[
              const SizedBox(height: 14),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// Two fields side by side, 12 px apart.
class SellerFieldRow extends StatelessWidget {
  const SellerFieldRow({super.key, required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left),
        const SizedBox(width: 12),
        Expanded(child: right),
      ],
    );
  }
}

/// Label, 52 px box and an optional error under it (Figma "Field").
class _FieldFrame extends StatelessWidget {
  const _FieldFrame({
    required this.label,
    required this.child,
    this.error,
    this.height = 52,
  });

  final String label;
  final Widget child;
  final String? error;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final hasError = error != null && error!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: SellerText.label),
        const SizedBox(height: 6),
        Container(
          height: height,
          decoration: BoxDecoration(
            color: hasError ? AuthColors.errorSoft : SellerColors.card,
            border: Border.all(
              color: hasError ? AuthColors.error : SellerColors.border,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          clipBehavior: Clip.antiAlias,
          child: child,
        ),
        if (hasError) ...[
          const SizedBox(height: 6),
          Text(
            error!,
            style: SellerText.caption.copyWith(color: AuthColors.errorText),
          ),
        ],
      ],
    );
  }
}

/// A single-line text input in the seller style.
class SellerTextField extends StatelessWidget {
  const SellerTextField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.error,
    this.icon,
    this.prefix,
    this.suffix,
    this.keyboardType,
    this.inputFormatters,
    this.readOnly = false,
    this.onChanged,
    this.textInputAction = TextInputAction.next,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? error;

  /// Seller icon name, e.g. 'upload_pin'.
  final String? icon;
  final String? prefix;
  final String? suffix;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final bool readOnly;
  final ValueChanged<String>? onChanged;
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    return _FieldFrame(
      label: label,
      error: error,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                readOnly: readOnly,
                keyboardType: keyboardType,
                inputFormatters: inputFormatters,
                textInputAction: textInputAction,
                onChanged: onChanged,
                style: SellerText.body.copyWith(
                  color: readOnly ? SellerColors.muted : SellerColors.text,
                ),
                cursorColor: SellerColors.primary,
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: hint,
                  hintStyle: SellerText.body.copyWith(
                    color: SellerColors.muted,
                  ),
                  // Icons, not prefixText/suffixText, so "$" and units
                  // show even before typing.
                  prefixIcon: prefix == null
                      ? null
                      : Text(prefix!, style: SellerText.body),
                  prefixIconConstraints: const BoxConstraints(),
                  suffixIcon: suffix == null
                      ? null
                      : Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Text(
                            suffix!,
                            style: SellerText.body.copyWith(
                              color: SellerColors.muted,
                            ),
                          ),
                        ),
                  suffixIconConstraints: const BoxConstraints(),
                ),
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 8),
              SvgPicture.asset('assets/icons/$icon.svg'),
            ],
          ],
        ),
      ),
    );
  }
}

/// A 112 px multi-line input (Figma "Text area").
class SellerTextArea extends StatelessWidget {
  const SellerTextArea({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.error,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return _FieldFrame(
      label: label,
      error: error,
      height: 112,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: TextField(
          controller: controller,
          maxLines: null,
          expands: true,
          maxLength: 2000,
          keyboardType: TextInputType.multiline,
          textAlignVertical: TextAlignVertical.top,
          style: SellerText.body,
          cursorColor: SellerColors.primary,
          decoration: InputDecoration(
            isCollapsed: true,
            border: InputBorder.none,
            counterText: '',
            hintText: hint,
            hintStyle: SellerText.body.copyWith(color: SellerColors.muted),
          ),
        ),
      ),
    );
  }
}

/// A box that opens a picker: dropdowns, dates and multi-selects.
class SellerSelectField extends StatelessWidget {
  const SellerSelectField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.placeholder = 'Choose',
    this.error,
    this.icon = 'upload_down',
  });

  final String label;

  /// Shown text, or null for the muted [placeholder].
  final String? value;
  final VoidCallback onTap;
  final String placeholder;
  final String? error;
  final String icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$label: ${value ?? placeholder}',
      excludeSemantics: true,
      child: _FieldFrame(
        label: label,
        error: error,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value ?? placeholder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SellerText.body.copyWith(
                      color: value == null
                          ? SellerColors.muted
                          : SellerColors.text,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SvgPicture.asset('assets/icons/$icon.svg'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Pill-shaped choice (Figma "Choice chip"): 44 px tall, green when selected.
class SellerChoiceChip extends StatelessWidget {
  const SellerChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? SellerColors.softGreen : SellerColors.card,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? SellerColors.primary : SellerColors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: SellerText.label.copyWith(
                  color: selected ? SellerColors.greenText : SellerColors.text,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A label over a wrap of choice chips; one choice at a time.
class SellerChoiceGroup<T> extends StatelessWidget {
  const SellerChoiceGroup({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: SellerText.label),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (value, text) in options)
              SellerChoiceChip(
                label: text,
                selected: value == selected,
                onTap: () => onSelected(value),
              ),
          ],
        ),
      ],
    );
  }
}

/// 52 px outlined button with a 1.5 px green border (Figma "Button /
/// Secondary"), with an optional icon.
class SellerSecondaryButton extends StatelessWidget {
  const SellerSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: SellerColors.card,
          foregroundColor: SellerColors.greenText,
          side: const BorderSide(color: SellerColors.primary, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: SellerText.subhead.copyWith(fontFamily: Fonts.inter),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              SvgPicture.asset('assets/icons/$icon.svg'),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}

/// 52 px green button (Figma "Button / Primary"); shows a spinner while
/// [busy].
class SellerPrimaryButton extends StatelessWidget {
  const SellerPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: SellerColors.primary,
          foregroundColor: SellerColors.card,
          disabledBackgroundColor: SellerColors.primary.withValues(alpha: 0.6),
          disabledForegroundColor: SellerColors.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: SellerText.subhead.copyWith(fontFamily: Fonts.inter),
        ),
        child: busy
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: SellerColors.card,
                ),
              )
            : Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

/// Bottom sheet listing [options]; returns the chosen value.
Future<String?> showSellerOptions(
  BuildContext context, {
  required String title,
  required List<(String, String)> options,
  String? selected,
}) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: SellerColors.card,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.7,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(title, style: SellerText.heading),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final (value, text) in options)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                      ),
                      title: Text(text, style: SellerText.body),
                      trailing: value == selected
                          ? const Icon(
                              Icons.check_rounded,
                              color: SellerColors.primary,
                            )
                          : null,
                      onTap: () => Navigator.of(context).pop(value),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Bottom sheet with checkboxes; returns the new selection, or null when
/// dismissed.
Future<List<String>?> showSellerMultiSelect(
  BuildContext context, {
  required String title,
  required List<String> options,
  required List<String> selected,
}) {
  final chosen = {...selected};
  return showModalBottomSheet<List<String>>(
    context: context,
    backgroundColor: SellerColors.card,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(title, style: SellerText.heading),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final option in options)
                      CheckboxListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                        ),
                        activeColor: SellerColors.primary,
                        title: Text(option, style: SellerText.body),
                        value: chosen.contains(option),
                        onChanged: (on) => setState(
                          () => on == true
                              ? chosen.add(option)
                              : chosen.remove(option),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: SellerPrimaryButton(
                  label: 'Done',
                  onPressed: () => Navigator.of(context).pop([
                    for (final o in options)
                      if (chosen.contains(o)) o,
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 96 px photo with a remove button, tagged "Main" when first (Figma
/// "Image tile").
class SellerPhotoTile extends StatelessWidget {
  const SellerPhotoTile({
    super.key,
    required this.image,
    required this.main,
    required this.onRemove,
  });

  final ImageProvider image;
  final bool main;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 96,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ColoredBox(
                color: SellerColors.softOrange,
                child: Image(
                  image: ResizeImage.resizeIfNeeded(288, null, image),
                  fit: BoxFit.cover,
                  semanticLabel: main ? 'Main product photo' : 'Product photo',
                  errorBuilder: (_, _, _) => const Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: SellerColors.muted,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 62,
            top: 6,
            child: Semantics(
              button: true,
              label: 'Remove photo',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onRemove,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: SellerColors.card,
                    shape: BoxShape.circle,
                  ),
                  child: SvgPicture.asset('assets/icons/upload_remove.svg'),
                ),
              ),
            ),
          ),
          if (main)
            Positioned(
              left: 6,
              top: 70,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: SellerColors.primary,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  'Main',
                  style: SellerText.micro.copyWith(color: SellerColors.card),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Rounded rectangle outlined with dashes (Figma "Image upload" border).
class DashedBorderPainter extends CustomPainter {
  const DashedBorderPainter({
    required this.color,
    this.radius = 16,
    this.strokeWidth = 1.5,
    this.dash = 6,
    this.gap = 4,
  });

  final Color color;
  final double radius;
  final double strokeWidth;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          rect.deflate(strokeWidth / 2),
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + dash), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorderPainter old) =>
      old.color != color || old.radius != radius;
}
