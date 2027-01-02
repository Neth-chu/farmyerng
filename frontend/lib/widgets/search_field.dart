import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/brand.dart';

const searchHint = 'Search vegetables, fruits, farms…';

/// Looks like a search field and opens the Search page (Figma "Search
/// field" on Home and Categories).
class SearchLink extends StatelessWidget {
  const SearchLink({
    super.key,
    required this.onTap,
    this.hint = searchHint,
    this.icon = 'categories_search',
    this.gap = 10,
    this.radius = 17,
    this.fontSize = 15,
  });

  final VoidCallback? onTap;
  final String hint;

  /// Name of an icon in assets/icons, and the space after it.
  final String icon;
  final double gap;
  final double radius;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Search',
      excludeSemantics: true,
      child: Material(
        color: Brand.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: const BorderSide(color: SellerColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 17),
              child: Row(
                children: [
                  SvgPicture.asset('assets/icons/$icon.svg'),
                  SizedBox(width: gap),
                  Expanded(
                    child: Text(
                      hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: fontSize,
                        color: SellerColors.muted,
                      ),
                    ),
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

/// The field on the Search page.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(17),
      borderSide: BorderSide(color: color),
    );
    return ValueListenableBuilder(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        autofocus: value.text.isEmpty,
        onSubmitted: onSubmitted,
        textInputAction: TextInputAction.search,
        maxLength: 100,
        buildCounter:
            (_, {required currentLength, required isFocused, maxLength}) =>
                null,
        style: const TextStyle(
          fontSize: 15,
          height: 22 / 15,
          color: SellerColors.text,
        ),
        decoration: InputDecoration(
          hintText: searchHint,
          hintMaxLines: 1,
          hintStyle: const TextStyle(
            color: SellerColors.muted,
            overflow: TextOverflow.ellipsis,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsets.fromLTRB(17, 0, 6, 0),
            child: SvgPicture.asset('assets/icons/categories_search.svg'),
          ),
          prefixIconConstraints: const BoxConstraints(),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: controller.clear,
                  icon: const Icon(
                    Icons.close,
                    size: 18,
                    color: SellerColors.muted,
                  ),
                ),
          suffixIconConstraints: const BoxConstraints(maxHeight: 44),
          filled: true,
          fillColor: Brand.card,
          isDense: true,
          contentPadding: const EdgeInsets.fromLTRB(0, 13, 12, 13),
          enabledBorder: border(SellerColors.border),
          focusedBorder: border(SellerColors.secondary),
        ),
      ),
    );
  }
}
