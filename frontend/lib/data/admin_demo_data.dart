/// Fictional records for the admin design preview; no API requests are made.
class AdminDemoOrder {
  const AdminDemoOrder(
    this.id,
    this.customer,
    this.farm,
    this.product,
    this.total,
    this.status,
  );

  final String id;
  final String customer;
  final String farm;
  final String product;
  final double total;
  final String status;
}

const adminDemoOrders = [
  AdminDemoOrder(
    'FY-1048',
    'Sophea Chan',
    'Sokha Organic Farm',
    'Fresh tomatoes · 3 kg',
    12.50,
    'Pending',
  ),
  AdminDemoOrder(
    'FY-1047',
    'Dara Lim',
    'Green Valley Farm',
    'Mangoes · 5 kg',
    18.00,
    'Processing',
  ),
  AdminDemoOrder(
    'FY-1046',
    'Bopha Sok',
    'Morning Harvest',
    'Mixed vegetables · 1 box',
    24.00,
    'Delivered',
  ),
  AdminDemoOrder(
    'FY-1045',
    'Vannak Chea',
    'Sokha Organic Farm',
    'Cucumbers · 2 kg',
    6.00,
    'Delivered',
  ),
  AdminDemoOrder(
    'FY-1044',
    'Lina Meas',
    'Green Valley Farm',
    'Bananas · 3 kg',
    9.50,
    'Cancelled',
  ),
];

const adminDemoFarms = [
  (name: 'Sokha Organic Farm', location: 'Kandal', products: 24, sales: 1280),
  (name: 'Green Valley Farm', location: 'Kampot', products: 18, sales: 960),
  (name: 'Morning Harvest', location: 'Battambang', products: 32, sales: 845),
];
