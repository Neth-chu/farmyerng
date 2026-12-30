import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/api_config.dart';
import '../data/farmer_api.dart' show FormApiException;
import '../data/order_api.dart';
import '../data/payway_api.dart';
import '../theme/brand.dart';
import '../widgets/round_back_button.dart';
import '../widgets/skeleton.dart';
import '../widgets/summary_card.dart';

class PaywayPaymentScreen extends StatefulWidget {
  const PaywayPaymentScreen({super.key, required this.payment});
  final PaywayPayment payment;
  @override
  State<PaywayPaymentScreen> createState() => _PaywayPaymentScreenState();
}

class _PaywayPaymentScreenState extends State<PaywayPaymentScreen>
    with WidgetsBindingObserver {
  late PaywayPayment _payment = widget.payment;
  Timer? _timer;
  bool _checking = false;
  bool _opening = false;
  bool _completed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _check());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _check();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _check() async {
    if (_checking || _completed || !mounted) return;
    if (WidgetsBinding.instance.lifecycleState != null &&
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    setState(() => _checking = true);
    try {
      final payment = await PaywayApi.instance.check(_payment.id);
      if (!mounted) return;
      setState(() {
        _payment = payment;
        _error = null;
      });
      if (payment.terminal) _timer?.cancel();
      if (payment.paid) {
        _completed = true;
        OrderApi.ordersChanged.value++;
        if (mounted) Navigator.of(context).pop(payment.order);
      } else if (payment.terminal && payment.status != 'review') {
        await PaywayApi.instance.finishAttempt();
      }
    } on FormApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _open({bool aba = false}) async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      final link = aba ? _payment.abaDeeplink : _payment.checkoutUrl;
      if (link == null) {
        throw const FormApiException(
          'This payment link is unavailable. Check payment status.',
        );
      }
      final uri = aba
          ? Uri.parse(link)
          : Uri.parse(ApiConfig.baseUrl).resolve(link);
      final valid = aba
          ? ['abamobilebank', 'https'].contains(uri.scheme)
          : uri.origin == Uri.parse(ApiConfig.baseUrl).origin;
      if (!valid ||
          !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw const FormApiException(
          'Could not open the payment app. Use the secure checkout instead.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is FormApiException
              ? e.message
              : 'Could not open payment. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Widget _qr(String source) {
    const fallback = Padding(
      padding: EdgeInsets.all(24),
      child: Text('QR preview unavailable. Open secure checkout to pay.'),
    );
    try {
      if (source.startsWith('data:image/png;base64,')) {
        return Image.memory(
          base64Decode(source.split(',').last),
          fit: BoxFit.contain,
          errorBuilder: (_, error, stack) => fallback,
        );
      }
      if (Uri.tryParse(source)?.scheme == 'https') {
        return Image.network(
          source,
          fit: BoxFit.contain,
          loadingBuilder: (_, child, progress) => progress == null
              ? child
              : const Skeleton(
                  label: 'Loading the QR code',
                  child: AspectRatio(aspectRatio: 1, child: Bone(radius: 16)),
                ),
          errorBuilder: (_, error, stack) => fallback,
        );
      }
    } catch (_) {
      return fallback;
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final expired = DateTime.now().isAfter(_payment.expiresAt);
    final message = switch (_payment.status) {
      'expired' => 'This payment expired. Return to checkout to try again.',
      'failed' => 'Payment was not completed. Return to checkout to try again.',
      'review' =>
        'Your payment needs review. Please contact support before paying again.',
      _ =>
        expired
            ? 'Checking the final payment status. Please do not pay this QR again.'
            : _payment.qrImage == null
            ? 'Open secure checkout to pay, then come back here.'
            : 'Scan with a KHQR banking app, or open secure checkout on this phone.',
    };
    return Scaffold(
      backgroundColor: Brand.cream,
      appBar: AppBar(
        backgroundColor: Brand.cream,
        title: const Text('ABA PayWay'),
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: RoundBackButton(label: 'Back to checkout'),
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  '${dollars(_payment.amount)} ${_payment.currency}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    color: Brand.greenDark,
                  ),
                ),
                const SizedBox(height: 16),
                Text(message, textAlign: TextAlign.center),
                if (_payment.qrImage != null &&
                    !expired &&
                    !_payment.terminal) ...[
                  const SizedBox(height: 20),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 360),
                    child: _qr(_payment.qrImage!),
                  ),
                ],
                const SizedBox(height: 20),
                if (!_payment.terminal && !expired) ...[
                  if (_payment.abaDeeplink != null) ...[
                    GreenButton(
                      label: 'Open ABA Mobile',
                      loading: _opening,
                      onPressed: () => _open(aba: true),
                    ),
                    const SizedBox(height: 12),
                  ],
                  GreenButton(
                    label: 'Open secure checkout',
                    loading: _opening,
                    onPressed: _open,
                  ),
                  const SizedBox(height: 12),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Brand.red),
                    ),
                  ),
                OutlinedButton(
                  onPressed: _checking ? null : _check,
                  child: Text(
                    _checking ? 'Checking payment…' : 'Check payment status',
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Your order is confirmed only after payment is verified. Returning to checkout does not cancel a payment already sent.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Brand.textMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
