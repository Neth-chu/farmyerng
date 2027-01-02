import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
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

  /// Opens another app or the browser; tests replace it.
  static Future<bool> Function(Uri uri) launcher = (uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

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

  /// ABA Mobile did not open, most likely because it is not installed.
  bool _abaMissing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _check());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _check();
      if (_payment.isAbaPay &&
          _payment.abaDeeplink != null &&
          !_payment.terminal) {
        _open(aba: true);
      }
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

  /// Test mode only: pays the sample QR, then finishes like a real payment.
  Future<void> _payTest() async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      await PaywayApi.instance.payTest(_payment.id);
      await _check();
    } on FormApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  /// The store for this phone, when PayWay sent a proper link to it.
  Uri? get _abaStore {
    final uri = Uri.tryParse(
      (defaultTargetPlatform == TargetPlatform.iOS
              ? _payment.abaAppStore
              : _payment.abaPlayStore) ??
          '',
    );
    return uri?.scheme == 'https' &&
            ['apps.apple.com', 'play.google.com'].contains(uri?.host)
        ? uri
        : null;
  }

  Future<void> _getAba(Uri store) async {
    try {
      if (await PaywayPaymentScreen.launcher(store)) return;
    } catch (_) {
      // Same message as when it reports failure.
    }
    if (mounted) setState(() => _error = 'Could not open the app store.');
  }

  Future<void> _open({bool aba = false}) async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _error = null;
      _abaMissing = false;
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
      if (!valid || !await PaywayPaymentScreen.launcher(uri)) {
        throw const FormApiException('Could not open payment.');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _abaMissing = aba;
          _error = aba
              ? 'ABA Mobile did not open. Check that it is installed, or scan the QR from another phone.'
              : e is FormApiException
              ? e.message
              : 'Could not open payment. Please try again.';
        });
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
            : _payment.isTest
            ? 'This is a sample QR. Bank apps cannot pay it.'
            : _payment.isBakong
            ? 'Scan with Bakong, ABA Mobile or any KHQR bank app. '
                  'Paying on this phone? Screenshot the QR and open it in your bank app.'
            : _payment.isAbaPay && _payment.abaDeeplink != null
            ? 'Confirm the payment in ABA Mobile, then come back here.'
            : _payment.qrImage == null
            ? 'Open secure checkout to pay, then come back here.'
            : 'Scan with a KHQR banking app, or open secure checkout on this phone.',
    };
    final store = _abaMissing ? _abaStore : null;
    return Scaffold(
      backgroundColor: Brand.cream,
      appBar: AppBar(
        backgroundColor: Brand.cream,
        title: Text(_payment.isBakong ? 'Bakong KHQR' : 'ABA PayWay'),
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
                if (_payment.isTest) ...[
                  const _TestBanner(),
                  const SizedBox(height: 16),
                ],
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
                if (_payment.isBakong &&
                    _payment.qrString != null &&
                    !expired &&
                    !_payment.terminal) ...[
                  const SizedBox(height: 20),
                  _BakongQr(
                    data: _payment.qrString!,
                    merchant: _payment.merchantName,
                  ),
                ],
                const SizedBox(height: 20),
                if (_payment.isTest && !_payment.terminal && !expired) ...[
                  GreenButton(
                    label: 'Mark as paid (test)',
                    loading: _opening,
                    onPressed: _payTest,
                  ),
                  const SizedBox(height: 12),
                ] else if (!_payment.isBakong &&
                    !_payment.terminal &&
                    !expired) ...[
                  if (_payment.abaDeeplink != null) ...[
                    GreenButton(
                      label: 'Open ABA Mobile',
                      loading: _opening,
                      onPressed: () => _open(aba: true),
                    ),
                    const SizedBox(height: 12),
                    if (store != null) ...[
                      OutlinedButton(
                        onPressed: () => _getAba(store),
                        child: const Text('Get ABA Mobile'),
                      ),
                      const SizedBox(height: 12),
                    ],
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

class _TestBanner extends StatelessWidget {
  const _TestBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Brand.goldSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Brand.gold),
      ),
      child: const Text(
        'TEST – not a real payment',
        textAlign: TextAlign.center,
        style: TextStyle(fontWeight: FontWeight.w700, color: Brand.text),
      ),
    );
  }
}

/// KHQR card: red header, who gets the money, then the code on white so
/// bank apps can read it.
class _BakongQr extends StatelessWidget {
  const _BakongQr({required this.data, this.merchant});

  final String data;
  final String? merchant;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 280,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Brand.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Brand.border),
        ),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: CheckoutColors.bakong,
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: const Text(
                'KHQR',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Brand.card,
                ),
              ),
            ),
            if (merchant != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Text(
                  'Pay to $merchant',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            QrImageView(
              data: data,
              size: 260,
              padding: const EdgeInsets.all(16),
              backgroundColor: Brand.card,
              semanticsLabel: 'KHQR code',
            ),
          ],
        ),
      ),
    );
  }
}
