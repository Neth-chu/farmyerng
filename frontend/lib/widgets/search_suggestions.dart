import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/catalog_api.dart';
import '../data/models.dart';
import '../data/recent_searches.dart';
import '../theme/brand.dart';
import 'product_card.dart';

/// Figma "Customer · Search" before anything is typed: recent searches and
/// the most ordered products. Each part hides when it has nothing.
class SearchSuggestions extends StatefulWidget {
  const SearchSuggestions({
    super.key,
    required this.api,
    required this.onSearch,
    required this.onOpen,
  });

  final CatalogApi api;
  final ValueChanged<String> onSearch;
  final ValueChanged<Product> onOpen;

  @override
  State<SearchSuggestions> createState() => _SearchSuggestionsState();
}

class _SearchSuggestionsState extends State<SearchSuggestions> {
  List<Product> _popular = const [];

  @override
  void initState() {
    super.initState();
    RecentSearches.instance.load();
    _loadPopular();
  }

  Future<void> _loadPopular() async {
    try {
      final popular = await widget.api.fetchPopular();
      if (mounted) setState(() => _popular = popular);
    } on ApiException {
      // Only a suggestion: search works without it.
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: RecentSearches.instance,
      builder: (context, _) {
        final recent = RecentSearches.instance.terms;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (recent.isNotEmpty) ...[
              const _Title('Recent searches'),
              const SizedBox(height: 16),
              _Recent(terms: recent, onTap: widget.onSearch),
              const SizedBox(height: 16),
            ],
            if (_popular.isNotEmpty) ...[
              const _Title('Popular now'),
              const SizedBox(height: 16),
              ProductGrid(
                children: [
                  for (final p in _popular)
                    ProductCard(
                      key: ValueKey(p.id),
                      product: p,
                      onTap: () => widget.onOpen(p),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 18,
        height: 24 / 18,
        fontWeight: FontWeight.w700,
        color: SellerColors.text,
      ),
    );
  }
}

class _Recent extends StatelessWidget {
  const _Recent({required this.terms, required this.onTap});

  final List<String> terms;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Brand.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: const BorderSide(color: SellerColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 5),
        child: Column(
          children: [
            for (final (i, term) in terms.indexed) ...[
              if (i > 0)
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: SellerColors.border,
                ),
              Semantics(
                button: true,
                child: InkWell(
                  onTap: () => onTap(term),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: Row(
                      children: [
                        SvgPicture.asset('assets/icons/search_recent.svg'),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            term,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              height: 22 / 15,
                              color: SellerColors.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
