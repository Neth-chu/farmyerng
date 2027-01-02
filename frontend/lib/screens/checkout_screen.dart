import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/auth_session.dart';
import '../data/cart.dart';
import '../data/farmer_api.dart' show FormApiException;
import '../data/order_api.dart';
import '../data/payway_api.dart';
import '../theme/brand.dart';
import '../widgets/auth/auth_controls.dart';
import '../widgets/auth/auth_fields.dart';
import '../widgets/seller/seller_form.dart' show SellerText;
import '../widgets/round_back_button.dart';
import '../widgets/skeleton.dart';
import '../widgets/summary_card.dart';
import 'invoices/payment_success_screen.dart';
import 'order_placed_screen.dart';
import 'payway_payment_screen.dart';

const _heading = TextStyle(
  fontSize: 17,
  fontWeight: FontWeight.w700,
  color: SellerColors.text,
);

final _phonePattern = RegExp(r'^\+?[0-9 ()-]{6,20}$');

Duration _motionDuration(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : const Duration(milliseconds: 220);

/// Pointer feedback does not compete with the child's tap or scroll gestures.
class _PressFeedback extends StatefulWidget {
  const _PressFeedback({required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<_PressFeedback> createState() => _PressFeedbackState();
}

class _PressFeedbackState extends State<_PressFeedback>
    with SingleTickerProviderStateMixin {
  bool _pressed = false;
  late final AnimationController _controller =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 90),
        reverseDuration: const Duration(milliseconds: 200),
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_pressed) {
          _controller.reverse();
        }
      });
  late final Animation<double> _scale = _controller
      .drive(CurveTween(curve: Curves.easeOutCubic))
      .drive(Tween(begin: 1.0, end: 0.98));

  void _press() {
    if (!widget.enabled || MediaQuery.disableAnimationsOf(context)) return;
    _pressed = true;
    _controller.forward();
  }

  void _release({bool cancelled = false}) {
    _pressed = false;
    // Complete even a quick tap's short press before easing back to full size.
    if (cancelled || _controller.isCompleted) _controller.reverse();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pressed = false;
      _controller.reset();
    }
  }

  @override
  void didUpdateWidget(_PressFeedback oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _pressed = false;
      _controller.reset();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _press(),
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(cancelled: true),
      child: ScaleTransition(scale: _scale, child: widget.child),
    );
  }
}

AnimationStyle _sheetMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? AnimationStyle.noAnimation
    : const AnimationStyle(
        duration: Duration(milliseconds: 320),
        reverseDuration: Duration(milliseconds: 240),
      );

/// Figma "Checkout": delivery address and time, the order summary and the
/// way to pay. Pops with `true` once the order is placed (the cart is then
/// empty and "Order placed" is showing).
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key, this.cart});

  /// Defaults to [CartStore.instance].
  final CartStore? cart;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  CartStore get _cart => widget.cart ?? CartStore.instance;

  DeliveryAddress? _address;
  DeliverySlot _slot = DeliverySlot.today;
  PaymentMethod _method = PaymentMethod.cash;

  /// Codes of the online ways to pay the server offers right now.
  Set<String> _online = const {};
  bool _placing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    DeliveryAddress.load().then((saved) {
      if (mounted && saved != null && _address == null) {
        setState(() => _address = saved);
      }
    });
    _loadOnlineMethods();
  }

  Future<void>? _loadingMethods;

  /// Joins a load that is already running.
  Future<void> _loadOnlineMethods() =>
      _loadingMethods ??= _fetchMethods().whenComplete(() {
        _loadingMethods = null;
        if (mounted) setState(() {});
      });

  Future<void> _fetchMethods() async {
    try {
      final methods = await PaywayApi.instance.methods();
      if (mounted) setState(() => _online = methods);
    } on FormApiException {
      // Cash on delivery still works.
    }
  }

  bool _available(PaymentMethod method) =>
      method == PaymentMethod.cash || _online.contains(method.code);

  Future<void> _editAddress() async {
    final phone = AuthSession.instance.user?.phone ?? '';
    final address = await showModalBottomSheet<DeliveryAddress>(
      context: context,
      sheetAnimationStyle: _sheetMotion(context),
      isScrollControlled: true,
      backgroundColor: Brand.card,
      barrierColor: CheckoutColors.dim,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _AddressSheet(
        initial:
            _address ?? DeliveryAddress(label: 'Home', line: '', phone: phone),
      ),
    );
    if (address == null || !mounted) return;
    setState(() {
      _address = address;
      _error = null;
    });
    await address.save();
  }

  /// The last way to pay tapped, so a slow answer cannot undo a newer tap.
  PaymentMethod? _tapped;

  Future<void> _choose(PaymentMethod method) async {
    _tapped = method;
    if (!_available(method)) {
      // The list may still be loading, or its first load may have failed.
      final loading = _loadOnlineMethods();
      setState(() {});
      await loading;
      if (!mounted || _tapped != method) return;
    }
    if (!_available(method)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '${method.label} is not available right now. '
              'Pay with cash on delivery instead.',
            ),
          ),
        );
      return;
    }
    setState(() => _method = method);
  }

  Future<void> _pay() async {
    final address = _address;
    if (address == null || !address.isComplete) {
      await _editAddress();
      return;
    }
    if (_method == PaymentMethod.cash) {
      final confirmed = await showModalBottomSheet<bool>(
        context: context,
        sheetAnimationStyle: _sheetMotion(context),
        isScrollControlled: true,
        backgroundColor: Brand.card,
        barrierColor: CheckoutColors.dim,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => _CashConfirmSheet(total: _cart.total, slot: _slot),
      );
      if (confirmed != true || !mounted) return;
    }
    await _place(address);
  }

  Future<void> _place(DeliveryAddress address) async {
    final token = AuthSession.instance.token;
    if (token == null) {
      setState(() => _error = 'Sign in to place your order.');
      return;
    }
    setState(() {
      _placing = true;
      _error = null;
    });
    try {
      final PlacedOrder? order;
      if (_method == PaymentMethod.cash) {
        order = await OrderApi.instance.place(
          token,
          lines: _cart.lines,
          slot: _slot,
          method: _method,
          address: address,
        );
      } else {
        order = await _payOnline(address);
      }
      // Null: the customer came back without a confirmed payment.
      if (order == null || !mounted) return;
      final placed = order;
      _cart.clear();
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => placed.paymentMethod == PaymentMethod.cash
              ? OrderPlacedScreen(order: placed, slot: _slot)
              : PaymentSuccessScreen(order: placed),
        ),
        result: true,
      );
    } on FormApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  /// Starts a PayWay payment and waits on its screen. Returns the order once
  /// the server has verified the payment.
  Future<PlacedOrder?> _payOnline(DeliveryAddress address) async {
    final payment = await PaywayApi.instance.start(
      lines: _cart.lines,
      slot: _slot,
      method: _method,
      address: address,
    );
    if (!mounted) return null;
    final order = await Navigator.of(context).push<PlacedOrder>(
      MaterialPageRoute(builder: (_) => PaywayPaymentScreen(payment: payment)),
    );
    if (order != null) await PaywayApi.instance.finishAttempt();
    return order;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Brand.cream,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 444),
              child: ListenableBuilder(
                listenable: _cart,
                builder: (context, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Beside the button, so it shows wherever the page is scrolled.
                    if (_error != null) ...[
                      AuthErrorMessage(_error!),
                      const SizedBox(height: 12),
                    ],
                    _PressFeedback(
                      enabled: !_placing && !_cart.isEmpty,
                      child: GreenButton(
                        label: 'Pay ${dollars(_cart.total)}',
                        height: 50,
                        loading: _placing,
                        onPressed: _cart.isEmpty ? null : _pay,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListenableBuilder(
              listenable: _cart,
              builder: (context, _) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Heading(onBack: () => Navigator.of(context).maybePop()),
                    const SizedBox(height: 20),
                    const Text('Delivery address', style: _heading),
                    const SizedBox(height: 10),
                    _AddressCard(address: _address, onChange: _editAddress),
                    const SizedBox(height: 20),
                    const Text('Delivery time', style: _heading),
                    const SizedBox(height: 10),
                    _SlotPicker(
                      selected: _slot,
                      onSelect: (slot) => setState(() => _slot = slot),
                    ),
                    const SizedBox(height: 20),
                    SummaryCard(
                      gap: 9,
                      rows: [
                        ('Subtotal', dollars(_cart.subtotal)),
                        (
                          'Delivery',
                          _cart.delivery == 0
                              ? 'Free'
                              : dollars(_cart.delivery),
                        ),
                      ],
                      totalLabel: 'Total',
                      total: _cart.total,
                    ),
                    const SizedBox(height: 20),
                    const Text('Choose way to pay', style: _heading),
                    const SizedBox(height: 10),
                    for (final method in [
                      PaymentMethod.abaPay,
                      PaymentMethod.abaKhqr,
                      // Hidden, not greyed out, while the server has it off.
                      if (_available(PaymentMethod.bakongKhqr))
                        PaymentMethod.bakongKhqr,
                      PaymentMethod.cash,
                    ]) ...[
                      _PaymentOption(
                        method: method,
                        available: _available(method),
                        checking: _loadingMethods != null,
                        selected: method == _method,
                        onTap: () => _choose(method),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Theme(
                      data: Theme.of(
                        context,
                      ).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: EdgeInsets.zero,
                        title: const Text(
                          'More payment options',
                          style: TextStyle(
                            fontSize: 13,
                            color: SellerColors.muted,
                          ),
                        ),
                        children: [
                          for (final method in const [
                            PaymentMethod.card,
                            PaymentMethod.alipay,
                            PaymentMethod.wechat,
                          ]) ...[
                            _PaymentOption(
                              method: method,
                              available: _available(method),
                              checking: _loadingMethods != null,
                              selected: method == _method,
                              onTap: () => _choose(method),
                            ),
                            const SizedBox(height: 10),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _PressFeedback(
          child: RoundBackButton(label: 'Back to cart', onPressed: onBack),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Checkout',
                style: TextStyle(
                  fontSize: 32,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1,
                  color: SellerColors.text,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Confirm your delivery and payment.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: SellerColors.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// White rounded card that can be tapped.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.child,
    required this.onTap,
    this.selected = false,
    this.padding = const EdgeInsets.fromLTRB(13, 13, 16, 13),
  });

  final Widget child;
  final VoidCallback onTap;
  final bool selected;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return _PressFeedback(
      child: AnimatedContainer(
        duration: _motionDuration(context),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: selected ? CheckoutColors.selectedFill : Brand.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? CheckoutColors.selected : SellerColors.border,
            width: 1.2,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            splashColor: Brand.green.withValues(alpha: 0.1),
            highlightColor: Brand.green.withValues(alpha: 0.05),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({required this.address, required this.onChange});

  final DeliveryAddress? address;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final a = address;
    const muted = TextStyle(fontSize: 13, color: SellerColors.muted);
    return Semantics(
      button: true,
      label: a == null
          ? 'Add delivery address'
          : 'Delivery address: ${a.label}, ${a.line}, ${a.phone}. Change',
      excludeSemantics: true,
      child: _Tile(
        onTap: onChange,
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: SellerColors.softGreen,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SvgPicture.asset(
                'assets/icons/customer_nav_home_on.svg',
                width: 21,
                height: 21,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a == null ? 'Add delivery address' : a.label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: SellerColors.text,
                    ),
                  ),
                  const SizedBox(height: 3),
                  if (a == null)
                    const Text(
                      'Where should we bring your order?',
                      style: muted,
                    )
                  else ...[
                    Text(a.line, style: muted),
                    const SizedBox(height: 3),
                    Text(a.phone, style: muted),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              a == null ? 'Add' : 'Change',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: CheckoutColors.selected,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlotPicker extends StatelessWidget {
  const _SlotPicker({required this.selected, required this.onSelect});

  final DeliverySlot selected;
  final ValueChanged<DeliverySlot> onSelect;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, slot) in DeliverySlot.values.indexed) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                button: true,
                selected: slot == selected,
                label: '${slot.label}, ${slot.window}',
                excludeSemantics: true,
                child: _Tile(
                  selected: slot == selected,
                  onTap: () => onSelect(slot),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        slot.label,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: SellerColors.text,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          SvgPicture.asset(
                            slot == selected
                                ? 'assets/icons/checkout_clock_on.svg'
                                : 'assets/icons/checkout_clock.svg',
                            width: 15,
                            height: 15,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              slot.window,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: SellerColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PaymentOption extends StatelessWidget {
  const _PaymentOption({
    required this.method,
    required this.available,
    required this.checking,
    required this.selected,
    required this.onTap,
  });

  final PaymentMethod method;
  final bool available;

  /// Still asking the server which ways to pay it offers.
  final bool checking;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: available
          ? '${method.label}. ${method.description}'
          : checking
          ? '${method.label}. Checking'
          : '${method.label}. Not available',
      excludeSemantics: true,
      child: _Tile(
        selected: selected,
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(11, 11, 13, 11),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              SizedBox.square(dimension: 44, child: _PaymentLogo(method)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      method.label,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: SellerColors.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (method == PaymentMethod.card)
                      const _AcceptedCards()
                    else
                      Text(
                        method.description,
                        style: const TextStyle(
                          fontSize: 13,
                          color: CheckoutColors.optionText,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (available)
                SvgPicture.asset(
                  selected
                      ? 'assets/icons/checkout_radio_on.svg'
                      : 'assets/icons/checkout_radio.svg',
                  width: 24,
                  height: 24,
                )
              else if (checking)
                const Skeleton(label: null, child: Bone.circle(24))
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: SellerColors.neutral,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Unavailable',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: SellerColors.muted,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentLogo extends StatelessWidget {
  const _PaymentLogo(this.method);

  final PaymentMethod method;

  @override
  Widget build(BuildContext context) {
    final logo = method.logo;
    if (logo != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Image.asset(
          'assets/images/payments/$logo.png',
          width: 44,
          height: 44,
          fit: BoxFit.cover,
          errorBuilder: (_, error, stackTrace) => const ColoredBox(
            color: Brand.greenSoft,
            child: Center(
              child: Icon(Icons.payments_outlined, color: Brand.greenDark),
            ),
          ),
        ),
      );
    }
    if (method == PaymentMethod.bakongKhqr) {
      return Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: CheckoutColors.bakong,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Image.asset(
          'assets/images/payments/khqr.png',
          width: 34,
          height: 7.64,
          fit: BoxFit.contain,
          errorBuilder: (_, error, stackTrace) => const Text(
            'KHQR',
            style: TextStyle(
              color: Brand.card,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }
    return const CashLogo();
  }
}

/// Green tile with the cash note (Figma "Cash on delivery logo").
class CashLogo extends StatelessWidget {
  const CashLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: SellerColors.primary,
        borderRadius: BorderRadius.circular(9),
      ),
      child: SvgPicture.asset(
        'assets/icons/checkout_cash.svg',
        width: 28,
        height: 28,
      ),
    );
  }
}

class _AcceptedCards extends StatelessWidget {
  const _AcceptedCards();

  @override
  Widget build(BuildContext context) {
    Widget logo(String name, double width) => SizedBox(
      width: width,
      height: 20,
      child: Image.asset(
        'assets/images/payments/$name.png',
        fit: BoxFit.contain,
        errorBuilder: (_, error, stackTrace) =>
            const Icon(Icons.credit_card, size: 18, color: Brand.textMuted),
      ),
    );
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        logo('visa', 34),
        logo('mastercard', 34),
        logo('unionpay', 30),
        logo('jcb', 27),
      ],
    );
  }
}

/// Figma "Cash confirm sheet". Pops `true` for "Place order".
class _CashConfirmSheet extends StatelessWidget {
  const _CashConfirmSheet({required this.total, required this.slot});

  final double total;
  final DeliverySlot slot;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CashLogo(),
            const SizedBox(height: 14),
            const Text('Pay with cash on delivery?', style: SellerText.title),
            const SizedBox(height: 14),
            Text(
              'Have ${dollars(total)} ready when your order arrives '
              '${slot.label.toLowerCase()}, ${slot.window}.',
              style: SellerText.body,
            ),
            const SizedBox(height: 14),
            _PressFeedback(
              child: GreenButton(
                label: 'Place order',
                height: 54,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(false),
                style: OutlinedButton.styleFrom(
                  foregroundColor: SellerColors.greenText,
                  backgroundColor: Brand.card,
                  side: const BorderSide(color: SellerColors.border),
                  shape: const StadiumBorder(),
                  textStyle: SellerText.subhead.copyWith(
                    fontFamily: Fonts.inter,
                  ),
                ),
                child: const Text('Choose another way to pay'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Edits where the order goes. Pops the new [DeliveryAddress].
class _AddressSheet extends StatefulWidget {
  const _AddressSheet({required this.initial});

  final DeliveryAddress initial;

  @override
  State<_AddressSheet> createState() => _AddressSheetState();
}

class _AddressSheetState extends State<_AddressSheet> {
  static const _labels = ['Home', 'Work', 'Other'];

  late String _label = _labels.contains(widget.initial.label)
      ? widget.initial.label
      : 'Home';
  late final _line = TextEditingController(text: widget.initial.line);
  late final _phone = TextEditingController(text: widget.initial.phone);
  String? _lineError;
  String? _phoneError;

  @override
  void dispose() {
    _line.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _save() {
    final line = _line.text.trim();
    final phone = _phone.text.trim();
    setState(() {
      _lineError = line.isEmpty ? 'Enter the street and city.' : null;
      _phoneError = _phonePattern.hasMatch(phone)
          ? null
          : 'Enter a phone number the driver can call.';
    });
    if (_lineError != null || _phoneError != null) return;
    Navigator.of(
      context,
    ).pop(DeliveryAddress(label: _label, line: line, phone: phone));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedPadding(
      duration: _motionDuration(context),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Delivery address', style: SellerText.title),
              const SizedBox(height: 6),
              const Text(
                'Farms deliver around Phnom Penh.',
                style: SellerText.body,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                children: [
                  for (final label in _labels)
                    ChoiceChip(
                      label: Text(label),
                      selected: label == _label,
                      showCheckmark: false,
                      selectedColor: CheckoutColors.selectedFill,
                      backgroundColor: Brand.card,
                      side: BorderSide(
                        color: label == _label
                            ? CheckoutColors.selected
                            : SellerColors.border,
                      ),
                      shape: const StadiumBorder(),
                      labelStyle: SellerText.label.copyWith(
                        color: SellerColors.text,
                      ),
                      onSelected: (_) => setState(() => _label = label),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              AuthField(
                label: 'Address',
                hint: 'Street 271, Phnom Penh',
                icon: 'upload_pin',
                controller: _line,
                error: _lineError,
                autofillHints: const [AutofillHints.fullStreetAddress],
              ),
              const SizedBox(height: 14),
              AuthField(
                label: 'Phone for the driver',
                hint: '+855 12 345 678',
                icon: 'phone',
                controller: _phone,
                error: _phoneError,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ()-]')),
                ],
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.telephoneNumber],
                onSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 20),
              _PressFeedback(
                child: GreenButton(
                  label: 'Save address',
                  height: 54,
                  onPressed: _save,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
