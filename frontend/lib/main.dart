import 'package:flutter/material.dart';

import 'data/auth_session.dart';
import 'data/catalog_api.dart';
import 'data/cart.dart';
import 'screens/account_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/farmer/farmer_home_screen.dart';
import 'screens/home_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/splash_screen.dart';
import 'theme/brand.dart';
import 'widgets/auth/auth_controls.dart';
import 'widgets/customer_nav_bar.dart';

void main() {
  runApp(const FarmYerngApp());
}

class FarmYerngApp extends StatelessWidget {
  const FarmYerngApp({super.key, this.api});

  /// Injected in tests; defaults to the real backend.
  final CatalogApi? api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FarmYerng',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      // The home screen is designed for the light brand palette for now.
      themeMode: ThemeMode.light,
      // Tests pass [api] to skip the splash and sign-in flow.
      home: api == null ? const SplashScreen() : AppTabs(api: api),
    );
  }
}

/// Leaves the sign-in flow, clearing it from the back stack: farmers go to
/// their home, customers and guests to the shop.
void enterApp(BuildContext context) {
  final farmer = AuthSession.instance.user?.isFarmer ?? false;
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute<void>(
      builder: (_) => farmer ? const FarmerHomeScreen() : const AppTabs(),
    ),
    (_) => false,
  );
}

/// The customer app: Home, Cart, Orders and Profile tabs under the Figma
/// floating navigation. Categories is designed but not built yet.
class AppTabs extends StatefulWidget {
  const AppTabs({super.key, this.api});

  final CatalogApi? api;

  @override
  State<AppTabs> createState() => _AppTabsState();
}

class _AppTabsState extends State<AppTabs> {
  CustomerTab _tab = CustomerTab.home;

  @override
  void initState() {
    super.initState();
    CartStore.instance.load();
  }

  void _select(CustomerTab tab) {
    switch (tab) {
      case CustomerTab.home ||
          CustomerTab.cart ||
          CustomerTab.orders ||
          CustomerTab.profile:
        setState(() => _tab = tab);
      case CustomerTab.categories:
        showComingSoon(context, tab.label);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // The page scrolls behind the floating pill.
      extendBody: true,
      body: IndexedStack(
        index: switch (_tab) {
          CustomerTab.cart => 1,
          CustomerTab.orders => 2,
          CustomerTab.profile => 3,
          _ => 0,
        },
        children: [
          HomeScreen(
            api: widget.api,
            active: _tab == CustomerTab.home,
            onOpenAccount: () => setState(() => _tab = CustomerTab.profile),
          ),
          CartScreen(onShop: () => setState(() => _tab = CustomerTab.home)),
          OrdersScreen(
            active: _tab == CustomerTab.orders,
            onShop: () => setState(() => _tab = CustomerTab.home),
          ),
          const AccountScreen(),
        ],
      ),
      bottomNavigationBar: CustomerNavBar(selected: _tab, onSelect: _select),
    );
  }
}
