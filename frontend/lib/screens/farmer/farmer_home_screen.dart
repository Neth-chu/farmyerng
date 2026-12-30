import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../data/auth_session.dart';
import '../../theme/brand.dart';
import '../../widgets/auth/auth_controls.dart';
import '../../widgets/auth/auth_flow.dart';
import '../../widgets/farmer_picture.dart';
import 'my_products_screen.dart';
import 'seller_dashboard_screen.dart';
import 'upload_product_screen.dart';

/// The seller app for signed-in farmers: Dashboard, My Products and Profile
/// tabs, with the Figma bottom navigation; Add Product opens the upload
/// form. Orders is designed but not built yet.
class FarmerHomeScreen extends StatefulWidget {
  const FarmerHomeScreen({super.key});

  @override
  State<FarmerHomeScreen> createState() => _FarmerHomeScreenState();
}

enum _Tab { dashboard, products, upload, orders, profile }

class _FarmerHomeScreenState extends State<FarmerHomeScreen> {
  _Tab _tab = _Tab.dashboard;

  void _select(_Tab tab) {
    switch (tab) {
      case _Tab.dashboard || _Tab.products || _Tab.profile:
        setState(() => _tab = tab);
      case _Tab.upload:
        UploadProductScreen.open(context);
      case _Tab.orders:
        showComingSoon(context, 'Orders');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SellerColors.surface,
      body: IndexedStack(
        index: switch (_tab) {
          _Tab.products => 1,
          _Tab.profile => 2,
          _ => 0,
        },
        children: const [
          SellerDashboardScreen(),
          MyProductsScreen(),
          _FarmerProfileTab(),
        ],
      ),
      bottomNavigationBar: _SellerNavBar(selected: _tab, onSelect: _select),
    );
  }
}

class _SellerNavBar extends StatelessWidget {
  const _SellerNavBar({required this.selected, required this.onSelect});

  final _Tab selected;
  final ValueChanged<_Tab> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget item(_Tab tab, String icon, String label) => _NavItem(
      icon: icon,
      label: label,
      selected: selected == tab,
      onTap: () => onSelect(tab),
    );

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: SellerColors.card,
        border: Border(top: BorderSide(color: SellerColors.border)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Row(
            mainAxisSize: MainAxisSize.max,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              item(_Tab.dashboard, 'nav_home', 'Dashboard'),
              item(_Tab.products, 'nav_box', 'My Products'),
              Expanded(
                child: Semantics(
                  button: true,
                  label: 'Add Product',
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelect(_Tab.upload),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: SellerColors.accent,
                            shape: BoxShape.circle,
                          ),
                          child: SvgPicture.asset(
                            'assets/icons/seller_nav_plus.svg',
                          ),
                        ),
                        const SizedBox(height: 2),
                        const _NavLabel('Add Product', SellerColors.greenText),
                      ],
                    ),
                  ),
                ),
              ),
              item(_Tab.orders, 'nav_orders', 'Orders'),
              item(_Tab.profile, 'nav_person', 'Profile'),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? SellerColors.greenText : SellerColors.muted;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SvgPicture.asset(
                'assets/icons/seller_$icon.svg',
                colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
              ),
              const SizedBox(height: 4),
              _NavLabel(label, color),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavLabel extends StatelessWidget {
  const _NavLabel(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Text(
          text,
          maxLines: 1,
          style: TextStyle(
            fontSize: 12,
            height: 16 / 12,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ),
    );
  }
}

/// Stand-in for Figma "08 Farmer profile" until it is built: who is signed
/// in, and Log Out.
class _FarmerProfileTab extends StatelessWidget {
  const _FarmerProfileTab();

  @override
  Widget build(BuildContext context) {
    final user = AuthSession.instance.user;
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 12),
              const Center(
                child: ClipOval(
                  child: SizedBox.square(dimension: 96, child: FarmerPicture()),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                user?.name ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  height: 28 / 22,
                  fontWeight: FontWeight.w700,
                  color: SellerColors.text,
                ),
              ),
              if (user?.phone case final phone?)
                Text(
                  phone,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 20 / 14,
                    color: SellerColors.muted,
                  ),
                ),
              const SizedBox(height: 8),
              const Text(
                'Editing your farm profile is coming soon.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 18 / 13,
                  color: SellerColors.muted,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 52,
                child: OutlinedButton(
                  onPressed: () => signOut(context),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: SellerColors.card,
                    foregroundColor: SellerColors.greenText,
                    side: const BorderSide(color: SellerColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontFamily: Fonts.inter,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('Log Out'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
