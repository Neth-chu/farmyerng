import 'package:flutter/material.dart';

import '../data/auth_session.dart';
import '../theme/brand.dart';
import '../widgets/auth/auth_flow.dart';
import '../widgets/user_avatar.dart';

/// The signed-in customer's profile, with Log Out.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _signingOut = false;

  Future<void> _confirmSignOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to sign in again to shop.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: Brand.red),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _signingOut = true);
    await signOut(context);
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Brand.cream,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: AuthSession.instance,
          builder: (context, _) {
            final user = AuthSession.instance.user;
            return ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                24,
                20,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                const Text(
                  'My Account',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Brand.text,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Brand.card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Brand.border),
                  ),
                  child: Column(
                    children: [
                      UserAvatar(user: user, size: 88),
                      const SizedBox(height: 14),
                      Text(
                        user?.name ?? '',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Brand.text,
                        ),
                      ),
                      if (user?.email != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          user!.email!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Brand.textMuted,
                          ),
                        ),
                      ],
                      if (user?.telegramUsername != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Telegram @${user!.telegramUsername}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Brand.textMuted,
                          ),
                        ),
                      ],
                      if (user != null && user.email != null) ...[
                        const SizedBox(height: 12),
                        _VerifiedChip(verified: user.emailVerified),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: _signingOut ? null : _confirmSignOut,
                    icon: _signingOut
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.logout_rounded),
                    label: const Text('Log Out'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Brand.red,
                      side: const BorderSide(color: Brand.red),
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _VerifiedChip extends StatelessWidget {
  const _VerifiedChip({required this.verified});

  final bool verified;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: verified ? Brand.greenSoft : Brand.goldSoft,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            verified ? Icons.verified_rounded : Icons.error_outline_rounded,
            size: 16,
            color: verified ? Brand.green : Brand.brown,
          ),
          const SizedBox(width: 6),
          Text(
            verified ? 'Email verified' : 'Email not verified',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: verified ? Brand.greenDark : Brand.brown,
            ),
          ),
        ],
      ),
    );
  }
}
