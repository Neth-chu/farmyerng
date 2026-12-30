import 'package:flutter/material.dart';

import '../../data/admin_demo_data.dart';
import '../../theme/brand.dart';
import 'admin_catalog_panel.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _section = 0;
  bool _monthly = false;
  String _query = '';
  String _status = 'All';
  final _search = TextEditingController();

  static const _sections = ['Overview', 'Orders', 'Farmers', 'Catalog'];
  static const _icons = [
    Icons.space_dashboard_outlined,
    Icons.shopping_bag_outlined,
    Icons.agriculture_outlined,
    Icons.inventory_2_outlined,
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _select(int index) => setState(() => _section = index);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    return Scaffold(
      backgroundColor: Brand.cream,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _section,
              onDestinationSelected: _select,
              destinations: [
                for (var i = 0; i < _sections.length; i++)
                  NavigationDestination(
                    icon: Icon(_icons[i]),
                    label: _sections[i],
                  ),
              ],
            ),
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide) _sidebar(),
            Expanded(
              child: Column(
                children: [
                  _topbar(wide),
                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey(_section),
                      padding: EdgeInsets.all(
                        wide ? Spacing.five : Spacing.three,
                      ),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1320),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _heading(),
                              const SizedBox(height: Spacing.four),
                              if (_section == 0) ...[
                                _metrics(),
                                const SizedBox(height: Spacing.four),
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    if (constraints.maxWidth < 800) {
                                      return Column(
                                        children: [
                                          _sales(),
                                          const SizedBox(height: Spacing.four),
                                          _attention(),
                                        ],
                                      );
                                    }
                                    return Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(flex: 2, child: _sales()),
                                        const SizedBox(width: Spacing.four),
                                        Expanded(child: _attention()),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: Spacing.four),
                                _orders(),
                                const SizedBox(height: Spacing.four),
                                _farms(),
                              ] else if (_section == 1)
                                _orders()
                              else if (_section == 2)
                                _farms(),
                              if (_section == 3) const AdminCatalogPanel(),
                              const SizedBox(height: Spacing.four),
                              if (_section != 3)
                                const Text(
                                  'Design preview · All figures and records are sample data.',
                                  style: TextStyle(
                                    color: Brand.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sidebar() => Container(
    width: 232,
    decoration: const BoxDecoration(
      color: Brand.card,
      border: Border(right: BorderSide(color: Brand.border)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.all(Spacing.four),
          child: Row(
            children: [
              Icon(Icons.eco_rounded, color: Brand.green, size: 32),
              SizedBox(width: Spacing.two),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'FarmYerng',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      color: Brand.greenDark,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 12),
          child: Text(
            'WORKSPACE',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.8,
              color: Brand.textMuted,
            ),
          ),
        ),
        for (var i = 0; i < _sections.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: ListTile(
              selected: _section == i,
              selectedTileColor: Brand.greenSoft,
              selectedColor: Brand.greenDark,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              leading: Icon(_icons[i]),
              title: Text(_sections[i]),
              onTap: () => _select(i),
            ),
          ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.all(Spacing.three),
          child: Container(
            padding: const EdgeInsets.all(Spacing.three),
            decoration: BoxDecoration(
              color: Brand.greenSoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.spa_outlined, color: Brand.greenDark),
                SizedBox(height: Spacing.two),
                Text(
                  'Growing together',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Brand.greenDark,
                  ),
                ),
                SizedBox(height: Spacing.two),
                Text(
                  'Connecting local farms with healthier communities.',
                  style: TextStyle(
                    color: Brand.textMuted,
                    height: 1.5,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
        const ListTile(
          leading: CircleAvatar(
            backgroundColor: Brand.goldSoft,
            child: Text(
              'AD',
              style: TextStyle(color: Brand.brown, fontSize: 13),
            ),
          ),
          title: Text('Admin workspace', style: TextStyle(fontSize: 13)),
          subtitle: Text('Preview mode', style: TextStyle(fontSize: 11)),
        ),
        const SizedBox(height: Spacing.three),
      ],
    ),
  );

  Widget _topbar(bool wide) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: wide ? Spacing.five : Spacing.three,
      vertical: Spacing.three,
    ),
    decoration: const BoxDecoration(
      color: Brand.card,
      border: Border(bottom: BorderSide(color: Brand.border)),
    ),
    child: Row(
      children: [
        if (!wide) ...[
          const Icon(Icons.eco_rounded, color: Brand.green),
          const SizedBox(width: Spacing.two),
        ],
        Expanded(
          child: Text(
            wide ? 'Workspace / ${_sections[_section]}' : 'FarmYerng Admin',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Brand.text,
            ),
          ),
        ),
        _Badge(
          _section == 3 ? 'Live catalog' : 'Demo',
          color: Brand.brown,
          background: Brand.goldSoft,
        ),
      ],
    ),
  );

  Widget _heading() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        _section == 0
            ? 'A fresh look at your marketplace.'
            : _sections[_section],
        style: const TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          color: Brand.text,
          letterSpacing: -0.8,
        ),
      ),
      const SizedBox(height: Spacing.two),
      Text(switch (_section) {
        1 => 'Track every order, from the farm to the doorstep.',
        2 => 'Meet the growers behind your marketplace.',
        3 => 'Manage the products and categories customers see.',
        _ => 'Sales, growers, and orders — everything in one place.',
      }, style: const TextStyle(color: Brand.textMuted, height: 1.5)),
    ],
  );

  Widget _metrics() => LayoutBuilder(
    builder: (context, constraints) {
      final count = constraints.maxWidth >= 900
          ? 4
          : constraints.maxWidth >= 500
          ? 2
          : 1;
      const entries = [
        (
          label: 'Marketplace revenue',
          value: '\$12,480',
          note: '+12.8% this month',
          icon: Icons.payments_outlined,
        ),
        (
          label: 'Total orders',
          value: '348',
          note: '+8.2% this month',
          icon: Icons.shopping_bag_outlined,
        ),
        (
          label: 'Active farmers',
          value: '64',
          note: '6 joined this month',
          icon: Icons.agriculture_outlined,
        ),
        (
          label: 'Listed products',
          value: '1,286',
          note: 'Across 12 categories',
          icon: Icons.inventory_2_outlined,
        ),
      ];
      return Wrap(
        spacing: Spacing.three,
        runSpacing: Spacing.three,
        children: [
          for (final entry in entries)
            SizedBox(
              width:
                  (constraints.maxWidth - (count - 1) * Spacing.three) / count,
              child: _Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.label,
                            style: const TextStyle(
                              color: Brand.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Icon(entry.icon, color: Brand.green, size: 22),
                      ],
                    ),
                    const SizedBox(height: Spacing.three),
                    Text(
                      entry.value,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: Brand.text,
                      ),
                    ),
                    const SizedBox(height: Spacing.two),
                    Text(
                      entry.note,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Brand.greenDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );

  Widget _sales() {
    final values = _monthly
        ? [6.2, 8.1, 7.4, 9.6, 11.1, 12.48]
        : [1.1, 1.6, 1.3, 2.2, 1.8, 2.5, 1.9];
    final labels = _monthly
        ? ['Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']
        : ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final max = _monthly ? 15.0 : 3.0;
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Spacing.three,
            runSpacing: Spacing.two,
            children: [
              const Text(
                'Sales overview',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Week')),
                  ButtonSegment(value: true, label: Text('Month')),
                ],
                selected: {_monthly},
                showSelectedIcon: false,
                onSelectionChanged: (values) =>
                    setState(() => _monthly = values.first),
              ),
            ],
          ),
          const SizedBox(height: Spacing.three),
          Text(
            _monthly
                ? 'July–December 2026 · USD'
                : 'December 21–27, 2026 · USD',
            style: const TextStyle(fontSize: 12, color: Brand.textMuted),
          ),
          const SizedBox(height: Spacing.four),
          SizedBox(
            height: 180,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 42,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final value in [max, max / 2, 0])
                        Text(
                          '\$${value.toStringAsFixed(0)}k',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Brand.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: Brand.border)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < values.length; i++)
                          Expanded(
                            child: Tooltip(
                              message:
                                  '${labels[i]}: \$${(values[i] * 1000).toStringAsFixed(0)}',
                              child: Semantics(
                                label:
                                    '${labels[i]}, ${(values[i] * 1000).toStringAsFixed(0)} dollars',
                                child: FractionallySizedBox(
                                  heightFactor: values[i] / max,
                                  alignment: Alignment.bottomCenter,
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: i == values.length - 1
                                          ? Brand.greenDark
                                          : Brand.greenSoft,
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(7),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.two),
          Padding(
            padding: const EdgeInsets.only(left: 42),
            child: Row(
              children: [
                for (final label in labels)
                  Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Brand.textMuted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _attention() => _Panel(
    color: Brand.greenDark,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.wb_sunny_outlined, color: Brand.gold, size: 28),
        const SizedBox(height: Spacing.three),
        const Text(
          'A little care goes a long way.',
          style: TextStyle(
            color: Brand.card,
            fontSize: 23,
            fontWeight: FontWeight.w700,
            height: 1.25,
          ),
        ),
        const SizedBox(height: Spacing.three),
        const Text(
          '1 sample order is waiting to be processed. Help the next harvest reach its home.',
          style: TextStyle(color: Brand.greenSoft, height: 1.6),
        ),
        const SizedBox(height: Spacing.four),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: Brand.card,
            foregroundColor: Brand.greenDark,
          ),
          onPressed: () => setState(() {
            _section = 1;
            _status = 'Pending';
            _query = '';
            _search.clear();
          }),
          icon: const Icon(Icons.arrow_forward, size: 18),
          label: const Text('Review order'),
        ),
      ],
    ),
  );

  Widget _orders() {
    final orders = adminDemoOrders
        .where(
          (order) =>
              (_status == 'All' || order.status == _status) &&
              '${order.id} ${order.customer} ${order.farm} ${order.product}'
                  .toLowerCase()
                  .contains(_query.toLowerCase()),
        )
        .toList();
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recent orders',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: Spacing.three),
          TextField(
            controller: _search,
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: 'Search orders, customers, farms…',
              prefixIcon: const Icon(Icons.search, color: Brand.textMuted),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Brand.border),
              ),
              isDense: true,
            ),
          ),
          const SizedBox(height: Spacing.two),
          Wrap(
            spacing: Spacing.two,
            children: [
              for (final status in [
                'All',
                'Pending',
                'Processing',
                'Delivered',
                'Cancelled',
              ])
                ChoiceChip(
                  label: Text(status),
                  selected: _status == status,
                  onSelected: (_) => setState(() => _status = status),
                ),
            ],
          ),
          const SizedBox(height: Spacing.three),
          if (orders.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: Spacing.five),
              child: Center(
                child: Text(
                  'No orders match your search.',
                  style: TextStyle(color: Brand.textMuted),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth <
                    680 * MediaQuery.textScalerOf(context).scale(1)) {
                  return Column(
                    children: [
                      for (final order in orders)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${order.id} · ${order.customer}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${order.status} · \$${order.total.toStringAsFixed(2)}',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _orderDetails(order),
                        ),
                    ],
                  );
                }
                return SizedBox(
                  width: double.infinity,
                  child: DataTable(
                    horizontalMargin: 0,
                    columnSpacing: Spacing.three,
                    headingTextStyle: const TextStyle(
                      color: Brand.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                    dataTextStyle: const TextStyle(
                      color: Brand.text,
                      fontSize: 12,
                    ),
                    showCheckboxColumn: false,
                    columns: const [
                      DataColumn(label: Text('ORDER')),
                      DataColumn(label: Text('CUSTOMER')),
                      DataColumn(label: Text('FARM')),
                      DataColumn(label: Text('TOTAL'), numeric: true),
                      DataColumn(label: Text('STATUS')),
                    ],
                    rows: [
                      for (final order in orders)
                        DataRow(
                          onSelectChanged: (_) => _orderDetails(order),
                          cells: [
                            DataCell(Text(order.id)),
                            DataCell(Text(order.customer)),
                            DataCell(Text(order.farm)),
                            DataCell(
                              Text('\$${order.total.toStringAsFixed(2)}'),
                            ),
                            DataCell(
                              _Badge(
                                order.status,
                                color: order.status == 'Cancelled'
                                    ? Brand.red
                                    : order.status == 'Pending'
                                    ? Brand.brown
                                    : Brand.greenDark,
                                background: order.status == 'Pending'
                                    ? Brand.goldSoft
                                    : Brand.greenSoft,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                );
              },
            ),
          const SizedBox(height: Spacing.two),
          Text(
            '${orders.length} of ${adminDemoOrders.length} sample orders',
            style: const TextStyle(fontSize: 11, color: Brand.textMuted),
          ),
        ],
      ),
    );
  }

  void _orderDetails(AdminDemoOrder order) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Order ${order.id}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(order.customer),
          const SizedBox(height: Spacing.two),
          Text(order.farm),
          Text(order.product),
          const SizedBox(height: Spacing.three),
          Text('${order.status} · \$${order.total.toStringAsFixed(2)}'),
          const SizedBox(height: Spacing.three),
          const Text(
            'Sample order · Read-only preview',
            style: TextStyle(fontSize: 12, color: Brand.textMuted),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  Widget _farms() => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Featured growers',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: Spacing.two),
        const Text(
          'A snapshot of the farms growing with us.',
          style: TextStyle(color: Brand.textMuted, fontSize: 12),
        ),
        const SizedBox(height: Spacing.three),
        for (final farm in adminDemoFarms)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Spacing.two),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Brand.greenSoft,
                  child: Icon(Icons.grass, color: Brand.greenDark),
                ),
                const SizedBox(width: Spacing.three),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        farm.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: Spacing.one),
                      Text(
                        '${farm.location} · ${farm.products} products',
                        style: const TextStyle(
                          color: Brand.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Spacing.two),
                Text(
                  '\$${farm.sales}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Brand.greenDark,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.color = Brand.card});
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(Spacing.four),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: color == Brand.card ? Brand.border : color),
    ),
    child: child,
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.label, {required this.color, required this.background});
  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
    ),
  );
}
