import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/auth_api.dart' show AuthResult;
import '../../data/catalog_api.dart' show ApiException;
import '../../data/telegram_auth_api.dart';
import '../../theme/brand.dart';
import 'auth_controls.dart';
import 'auth_flow.dart';
import 'auth_layout.dart';

/// Opens a link outside the app; returns false if nothing could open it.
typedef LinkLauncher = Future<bool> Function(Uri url);

Future<bool> _openExternally(Uri url) =>
    launchUrl(url, mode: LaunchMode.externalApplication);

/// "Continue with Telegram" for both sign-in and sign-up.
///
/// Opens the FarmYerng bot in Telegram and waits while the customer taps
/// Start. Telegram tells the backend who they are; a new Telegram account
/// gets a new FarmYerng account. On success the app opens.
Future<void> continueWithTelegram(
  BuildContext context, {
  TelegramAuthApi? api,
  LinkLauncher? launch,
}) async {
  final result = await showModalBottomSheet<TelegramSignedIn>(
    context: context,
    isDismissible: false,
    isScrollControlled: true,
    enableDrag: false,
    backgroundColor: AuthColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => TelegramWaitSheet(
      api: api ?? TelegramAuthApi(),
      launch: launch ?? _openExternally,
    ),
  );
  if (result == null || !context.mounted) return;

  await completeSignIn(
    context,
    AuthResult(
      token: result.token,
      user: result.user,
      isNewUser: result.isNewUser,
    ),
  );
}

/// Waiting sheet shown while the customer confirms in Telegram.
/// Pops with [TelegramSignedIn] on success, or null when cancelled.
class TelegramWaitSheet extends StatefulWidget {
  const TelegramWaitSheet({super.key, required this.api, required this.launch});

  final TelegramAuthApi api;
  final LinkLauncher launch;

  @override
  State<TelegramWaitSheet> createState() => _TelegramWaitSheetState();
}

class _TelegramWaitSheetState extends State<TelegramWaitSheet>
    with WidgetsBindingObserver {
  TelegramLoginRequest? _request;
  Timer? _timer;
  bool _polling = false;
  bool _starting = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  // Check straight away when the customer comes back from Telegram.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _poll();
  }

  Future<void> _start() async {
    _timer?.cancel();
    setState(() {
      _starting = true;
      _error = null;
      _request = null;
    });
    try {
      final request = await widget.api.start();
      if (!mounted) return;
      setState(() {
        _request = request;
        _starting = false;
      });
      _timer = Timer.periodic(request.pollInterval, (_) => _poll());
      await _openTelegram();
    } on ApiException catch (e) {
      if (mounted) _fail(e.message);
    }
  }

  Future<void> _openTelegram() async {
    final request = _request;
    if (request == null) return;
    final opened = await widget.launch(request.botUrl);
    if (!opened && mounted) {
      _fail('Could not open Telegram. Is it installed on this phone?');
    }
  }

  Future<void> _poll() async {
    final request = _request;
    if (request == null || _polling || _error != null) return;
    _polling = true;
    try {
      final result = await widget.api.poll(request);
      if (!mounted || !identical(request, _request)) return;
      switch (result) {
        case TelegramPending():
          break;
        case TelegramExpired():
          _fail('This sign-in request expired. Please try again.');
        case TelegramSignedIn():
          _timer?.cancel();
          Navigator.of(context).pop(result);
      }
    } on ApiException {
      // A dropped poll is retried on the next tick.
    } finally {
      _polling = false;
    }
  }

  void _fail(String message) {
    _timer?.cancel();
    setState(() {
      _starting = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: AuthIcon('telegram', size: 52)),
            const SizedBox(height: 16),
            const Text(
              'Continue in Telegram',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                height: 30 / 24,
                fontWeight: FontWeight.w700,
                color: AuthColors.heading,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error ??
                  (_starting
                      ? 'Connecting…'
                      : 'Tap Start in the FarmYerng bot, then come back here. '
                            'New to FarmYerng? Your account is created for you.'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 21 / 14,
                color: error != null ? AuthColors.error : AuthColors.body,
              ),
            ),
            const SizedBox(height: 20),
            if (error == null) ...[
              const Center(
                child: SizedBox.square(
                  dimension: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AuthColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              AuthPrimaryButton(
                label: 'Open Telegram',
                onPressed: _request == null ? null : _openTelegram,
              ),
            ] else
              AuthPrimaryButton(label: 'Try Again', onPressed: _start),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                foregroundColor: AuthColors.muted,
                minimumSize: const Size.fromHeight(44),
              ),
              child: const Text(
                'Cancel',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
