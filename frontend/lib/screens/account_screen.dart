import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/auth_session.dart';
import '../data/invoice.dart' show spacedPhone;
import '../theme/brand.dart';
import '../widgets/auth/auth_controls.dart';
import '../widgets/auth/auth_flow.dart';
import '../widgets/page_heading.dart';
import '../widgets/summary_card.dart';
import '../widgets/user_avatar.dart';
import 'choose_account_screen.dart';
import 'invoices/invoice_history_screen.dart';
import 'notifications_screen.dart';

/// Figma "Profile": who is signed in, the account menu and Log out.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, this.onOrders, this.onFavorites});

  final VoidCallback? onOrders;
  final VoidCallback? onFavorites;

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
            style: FilledButton.styleFrom(backgroundColor: SellerColors.error),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _signingOut = true);
    await signOut(context);
  }

  void _signIn() => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const ChooseAccountTypeScreen()),
  );

  @override
  Widget build(BuildContext context) {
    void soon(String what) => showComingSoon(context, what);
    final rows = [
      _MenuRow(
        icon: 'profile_orders',
        label: 'My orders',
        onTap: widget.onOrders,
      ),
      _MenuRow(
        icon: 'profile_favorites',
        label: 'Favorites',
        onTap: widget.onFavorites,
      ),
      _MenuRow(
        icon: 'profile_notifications',
        label: 'Notifications',
        onTap: () => NotificationsScreen.open(context),
      ),
      _MenuRow(
        icon: 'profile_addresses',
        label: 'Delivery addresses',
        onTap: () => soon('Delivery addresses'),
      ),
      _MenuRow(
        symbol: 'QR',
        label: 'Payment methods',
        onTap: () => soon('Payment methods'),
      ),
      _MenuRow(
        icon: 'profile_invoices',
        label: 'Invoices and payments',
        onTap: () => AuthSession.instance.isSignedIn
            ? InvoiceHistoryScreen.open(context)
            : _signIn(),
      ),
      _MenuRow(
        symbol: 'Aa',
        label: 'Language',
        value: 'English',
        onTap: () => soon('Khmer'),
      ),
      _MenuRow(
        icon: 'profile_security',
        label: 'Password and security',
        onTap: () => soon('Password and security'),
      ),
      _MenuRow(
        icon: 'profile_settings',
        label: 'Settings',
        onTap: () => soon('Settings'),
      ),
      _MenuRow(
        icon: 'profile_help',
        label: 'Help and support',
        onTap: () => soon('Help and support'),
      ),
    ];

    return ColoredBox(
      color: Brand.cream,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListenableBuilder(
              listenable: AuthSession.instance,
              builder: (context, _) {
                final user = AuthSession.instance.user;
                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    13,
                    20,
                    24 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const PageHeading(
                        title: 'Profile',
                        subtitle: 'Your account, orders and settings.',
                      ),
                      const SizedBox(height: 20),
                      _AccountCard(
                        user: user,
                        onEdit: () => soon('Editing your profile'),
                      ),
                      const SizedBox(height: 20),
                      _Card(
                        padding: const EdgeInsets.fromLTRB(14, 4, 16, 4),
                        child: Column(
                          children: [
                            for (final (i, row) in rows.indexed) ...[
                              if (i > 0)
                                const Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: Brand.divider,
                                ),
                              row,
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (user == null)
                        GreenButton(label: 'Sign in', onPressed: _signIn)
                      else
                        _LogOutButton(
                          busy: _signingOut,
                          onPressed: _confirmSignOut,
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.padding, required this.child});

  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Brand.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: const BorderSide(color: SellerColors.border),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Picture or initials, the name, and the phone or email they sign in with.
class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.user, required this.onEdit});

  final AuthUser? user;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final user = this.user;
    final contact = switch (user) {
      null => 'Sign in to order and track deliveries.',
      AuthUser(:final phone?) => spacedPhone(phone),
      AuthUser(:final email?) => email,
      AuthUser(:final telegramUsername?) => 'Telegram @$telegramUsername',
      _ => null,
    };
    return _Card(
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      child: Row(
        children: [
          UserAvatar(user: user, size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user?.name ?? 'Guest',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: SellerColors.text,
                  ),
                ),
                if (contact != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    contact,
                    maxLines: user == null ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      color: SellerColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (user != null)
            Semantics(
              button: true,
              label: 'Edit profile',
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onEdit,
                child: const Padding(
                  padding: EdgeInsets.fromLTRB(14, 14, 0, 14),
                  child: Text(
                    'Edit',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: CheckoutColors.selected,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One line of the account menu: a green tile with an [icon] or a short
/// [symbol], the label, an optional [value] and a chevron.
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    this.icon,
    this.symbol,
    required this.label,
    this.value,
    required this.onTap,
  });

  final String? icon;
  final String? symbol;
  final String label;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: value == null ? label : '$label, $value',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: SellerColors.softGreen,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: icon != null
                    ? SvgPicture.asset('assets/icons/$icon.svg')
                    : Text(
                        symbol ?? '',
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: CheckoutColors.selected,
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: SellerColors.text,
                  ),
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 14),
                Text(
                  value!,
                  style: const TextStyle(
                    fontSize: 14,
                    color: SellerColors.muted,
                  ),
                ),
              ],
              const SizedBox(width: 14),
              RotatedBox(
                quarterTurns: 3,
                child: SvgPicture.asset('assets/icons/profile_chevron.svg'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LogOutButton extends StatelessWidget {
  const _LogOutButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: OutlinedButton(
        onPressed: busy ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: Brand.card,
          foregroundColor: SellerColors.error,
          side: const BorderSide(color: SellerColors.border),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: Fonts.inter,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: busy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Log out'),
      ),
    );
  }
}
