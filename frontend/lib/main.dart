import 'package:flutter/material.dart';

import 'data/auth_session.dart';
import 'data/catalog_api.dart';
import 'data/cart.dart';
import 'screens/account_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/categories_screen.dart';
import 'screens/favorites_screen.dart';
import 'screens/farmer/farmer_home_screen.dart';
import 'screens/home_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/splash_screen.dart';
import 'theme/brand.dart';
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
      scrollBehavior: const NoStretchScrollBehavior(),
      // Tests pass [api] to skip the splash and sign-in flow.
      home: api == null ? const SplashScreen() : AppTabs(api: api),
    );
  }
}

/// Android would stretch the whole page when it is pulled past its top or
/// bottom; here it just stops. Pull to refresh still works.
class NoStretchScrollBehavior extends MaterialScrollBehavior {
  const NoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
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

/// The customer app: Home, Categories, Cart, Orders and Profile tabs under
/// the Figma floating navigation.
class AppTabs extends StatefulWidget {
  const AppTabs({super.key, this.api});

  final CatalogApi? api;

  @override
  State<AppTabs> createState() => _AppTabsState();
}

class _AppTabsState extends State<AppTabs> {
  CustomerTab _tab = CustomerTab.home;

  /// Favorites, opened from Profile; no tab is highlighted while it shows.
  bool _favorites = false;

  /// The category or Search page open in the Categories tab, if any.
  String? _browsing;

  /// Search was opened from Home, so its back arrow returns there.
  bool _searchFromHome = false;

  void _shop() => _select(CustomerTab.home);

  @override
  void initState() {
    super.initState();
    CartStore.instance.load();
    requestedTab.addListener(_openRequested);
  }

  @override
  void dispose() {
    requestedTab.removeListener(_openRequested);
    super.dispose();
  }

  /// A page above the tabs asked for one of them ([openTab]).
  void _openRequested() {
    final tab = requestedTab.value;
    if (tab == null) return;
    requestedTab.value = null;
    _select(tab);
  }

  void _select(CustomerTab tab) {
    setState(() {
      _tab = tab;
      _favorites = false;
      _browsing = null;
      _searchFromHome = false;
    });
  }

  /// Opens a category or the Search page; null goes back.
  void _browse(String? id) {
    if (id == null && _searchFromHome) return _select(CustomerTab.home);
    setState(() {
      _browsing = id;
      _searchFromHome = false;
    });
  }

  void _searchFromHomeScreen() => setState(() {
    _tab = CustomerTab.categories;
    _browsing = CategoriesScreen.searchPage;
    _searchFromHome = true;
  });

  @override
  Widget build(BuildContext context) {
    bool showing(CustomerTab tab) => !_favorites && _tab == tab;
    return PopScope(
      // Back leaves Favorites for Profile. Categories handles its own pages.
      canPop: !_favorites,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _favorites = false);
      },
      child: Theme(
        data: designText(Theme.of(context)),
        child: Scaffold(
          // The page scrolls behind the floating pill.
          extendBody: true,
          body: IndexedStack(
            index: _favorites
                ? 4
                : switch (_tab) {
                    CustomerTab.cart => 1,
                    CustomerTab.orders => 2,
                    CustomerTab.profile => 3,
                    CustomerTab.categories => 5,
                    CustomerTab.home => 0,
                  },
            children: [
              HomeScreen(
                api: widget.api,
                active: showing(CustomerTab.home),
                onSearch: _searchFromHomeScreen,
              ),
              CartScreen(onShop: _shop),
              OrdersScreen(active: showing(CustomerTab.orders), onShop: _shop),
              AccountScreen(
                onOrders: () => _select(CustomerTab.orders),
                onFavorites: () => setState(() => _favorites = true),
              ),
              FavoritesScreen(
                api: widget.api,
                active: _favorites,
                onShop: _shop,
              ),
              CategoriesScreen(
                api: widget.api,
                active: showing(CustomerTab.categories),
                browsing: _browsing,
                onBrowse: _browse,
              ),
            ],
          ),
          bottomNavigationBar: CustomerNavBar(
            selected: _favorites ? null : _tab,
            onSelect: _select,
          ),
        ),
      ),
    );
  }
}
