import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/auth_session.dart';
import '../data/cart.dart';
import '../theme/brand.dart';
import '../widgets/summary_card.dart';
import 'checkout_screen.dart';
import 'choose_account_screen.dart';

/// Figma "Cart": the customer's picks, the order summary and Checkout.
class CartScreen extends StatelessWidget {
  const CartScreen({super.key, this.cart, this.onShop});

  /// Defaults to [CartStore.instance].
  final CartStore? cart;

  /// Opens the shop from the empty cart.
  final VoidCallback? onShop;

  @override
  Widget build(BuildContext context) {
    final store = cart ?? CartStore.instance;
    return ColoredBox(
      color: Brand.cream,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListenableBuilder(
              listenable: store,
              builder: (context, _) => ListView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  13,
                  20,
                  24 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  const _Heading(),
                  const SizedBox(height: 23),
                  if (store.isEmpty)
                    _Empty(onShop: onShop)
                  else ...[
                    _ItemsHeading(count: store.count),
                    const SizedBox(height: 13),
                    for (final (i, line) in store.lines.indexed) ...[
                      _CartItem(
                        line: line,
                        onChange: (q) =>
                            _setQuantity(context, store, line, i, q),
                      ),
                      const SizedBox(height: 12),
                    ],
                    const SizedBox(height: 11),
                    _Summary(store: store),
                    const SizedBox(height: 23),
                    _CheckoutButton(onPressed: () => _checkout(context, store)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Opens Checkout; guests are asked to sign in first. Once the order is
  /// placed the shop is shown behind "Order placed".
  Future<void> _checkout(BuildContext context, CartStore store) async {
    final navigator = Navigator.of(context);
    if (!AuthSession.instance.isSignedIn) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Sign in to check out. Your cart is saved.'),
            action: SnackBarAction(
              label: 'Sign in',
              onPressed: () => navigator.push(
                MaterialPageRoute<void>(
                  builder: (_) => const ChooseAccountTypeScreen(),
                ),
              ),
            ),
          ),
        );
      return;
    }
    final placed = await navigator.push<bool>(
      MaterialPageRoute(builder: (_) => CheckoutScreen(cart: store)),
    );
    if (placed == true) onShop?.call();
  }

  /// Changes a quantity; at 0 the product leaves the cart, with "Undo".
  void _setQuantity(
    BuildContext context,
    CartStore store,
    CartLine line,
    int index,
    int quantity,
  ) {
    store.setQuantity(line.product.id, quantity);
    if (quantity > 0) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${line.product.name} removed from your cart.'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => store.restore(CartLine(line.product, 1), index),
          ),
        ),
      );
  }
}

class _Heading extends StatelessWidget {
  const _Heading();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cart',
                style: TextStyle(
                  fontSize: 35,
                  height: 42 / 35,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1.2,
                  color: SellerColors.text,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Check your fresh picks before checkout.',
                style: TextStyle(
                  fontSize: 15,
                  height: 22 / 15,
                  color: SellerColors.muted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 50,
          height: 50,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: CustomerNavColors.selected,
            shape: BoxShape.circle,
          ),
          child: SvgPicture.asset('assets/icons/cart_badge.svg'),
        ),
      ],
    );
  }
}

class _ItemsHeading extends StatelessWidget {
  const _ItemsHeading({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Your items',
            style: TextStyle(
              fontSize: 20,
              height: 26 / 20,
              fontWeight: FontWeight.w700,
              color: SellerColors.text,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            color: CustomerNavColors.selected,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            count == 1 ? '1 item' : '$count items',
            style: const TextStyle(
              fontSize: 12,
              height: 16 / 12,
              fontWeight: FontWeight.w600,
              color: SellerColors.greenText,
            ),
          ),
        ),
      ],
    );
  }
}

class _CartItem extends StatelessWidget {
  const _CartItem({required this.line, required this.onChange});

  final CartLine line;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    final p = line.product;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 13, 12),
      decoration: BoxDecoration(
        color: Brand.card,
        border: Border.all(color: SellerColors.border),
        borderRadius: BorderRadius.circular(17),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(
              width: 74,
              height: 74,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: p.tint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(p.emoji, style: const TextStyle(fontSize: 40)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: SellerColors.text,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    p.farm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Brand.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text.rich(
                    TextSpan(
                      text: dollars(p.price),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: SellerColors.secondary,
                      ),
                      children: [
                        TextSpan(
                          text: ' / ${p.unit}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Brand.textMuted,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  dollars(line.total),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: SellerColors.text,
                  ),
                ),
                _Stepper(
                  name: p.name,
                  quantity: line.quantity,
                  onChange: onChange,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// − quantity + (Figma "Quantity stepper").
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.name,
    required this.quantity,
    required this.onChange,
  });

  final String name;
  final int quantity;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    Widget round({
      required String label,
      required String symbol,
      required Color color,
      required Color text,
      required VoidCallback? onTap,
    }) => Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: onTap == null ? color.withValues(alpha: 0.5) : color,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: 30,
            child: Center(
              child: Text(
                symbol,
                style: TextStyle(
                  fontSize: 21,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: text,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        round(
          label: quantity == 1 ? 'Remove $name' : 'Remove one $name',
          symbol: '−',
          color: SellerColors.neutral,
          text: SellerColors.text,
          onTap: () => onChange(quantity - 1),
        ),
        const SizedBox(width: 4),
        SizedBox(
          width: 24,
          child: Text(
            '$quantity',
            textAlign: TextAlign.center,
            semanticsLabel: '$quantity in cart',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: SellerColors.text,
            ),
          ),
        ),
        const SizedBox(width: 4),
        round(
          label: 'Add one $name',
          symbol: '+',
          color: SellerColors.accent,
          text: Brand.onGold,
          onTap: quantity >= CartStore.maxQuantity
              ? null
              : () => onChange(quantity + 1),
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.store});

  final CartStore store;

  @override
  Widget build(BuildContext context) {
    final delivery = store.delivery;
    return SummaryCard(
      rows: [
        ('Subtotal', dollars(store.subtotal)),
        ('Delivery', delivery == 0 ? 'Free' : dollars(delivery)),
      ],
      totalLabel: 'Total',
      total: store.total,
    );
  }
}

class _CheckoutButton extends StatelessWidget {
  const _CheckoutButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: SellerColors.primary,
          foregroundColor: Colors.white,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: Fonts.inter,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: const Text('Checkout'),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({this.onShop});

  final VoidCallback? onShop;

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
          const Text('🧺', style: TextStyle(fontSize: 48)),
          const SizedBox(height: 12),
          const Text(
            'Your cart is empty',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: SellerColors.text,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Tap + on a product to add it here.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: SellerColors.muted),
          ),
          if (onShop != null) ...[
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton(
                onPressed: onShop,
                style: OutlinedButton.styleFrom(
                  foregroundColor: SellerColors.greenText,
                  side: const BorderSide(
                    color: SellerColors.primary,
                    width: 1.5,
                  ),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontFamily: Fonts.inter,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: const Text('Browse fresh picks'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
