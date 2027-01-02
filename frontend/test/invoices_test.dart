import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:farmyerng/data/auth_session.dart';
import 'package:farmyerng/data/cart.dart';
import 'package:farmyerng/data/catalog_api.dart';
import 'package:farmyerng/data/invoice.dart';
import 'package:farmyerng/data/invoice_pdf.dart';
import 'package:farmyerng/data/order_api.dart';
import 'package:farmyerng/data/payway_api.dart';
import 'package:farmyerng/main.dart';
import 'package:farmyerng/screens/cart_screen.dart';
import 'package:farmyerng/screens/invoices/invoice_history_screen.dart';
import 'package:farmyerng/screens/invoices/invoice_screen.dart';
import 'package:farmyerng/screens/invoices/payment_status_screen.dart';
import 'package:farmyerng/screens/invoices/payment_success_screen.dart';
import 'package:farmyerng/screens/invoices/payment_summary_screen.dart';
import 'package:farmyerng/screens/orders_screen.dart';
import 'package:farmyerng/theme/brand.dart';
import 'package:farmyerng/widgets/invoice_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'orders_test.dart' show orderJson;
import 'support/test_setup.dart';
import 'widget_test.dart' show fakeApi;

Map<String, dynamic> invoiceJson({
  int id = 1,
  String day = '2026-12-19',
  String method = 'aba_khqr',
  String payment = 'paid',
  String status = 'paid',
  double total = 8,
  List<(String, String, double)>? items,
}) {
  final received = status == 'paid' || status == 'refunded';
  final number = '${day.replaceAll('-', '')}-00$id';
  final order = orderJson(
    id: id,
    number: 'ORD-$number',
    method: method,
    payment: payment,
    total: total,
    date: day,
    items: items == null
        ? null
        : [
            for (final (name, emoji, price) in items)
              {
                'product_id': 9,
                'name': name,
                'emoji': emoji,
                'farm': 'Dara Farm',
                'unit': 'kg',
                'unit_price': price,
                'quantity': 1,
                'line_total': price,
                'category': 'Vegetables',
              },
          ],
  );
  if (items == null) {
    for (final (i, c) in ['Fruits', 'Vegetables', 'Rice and grains'].indexed) {
      ((order['items'] as List)[i] as Map)['category'] = c;
    }
  }
  return order
    ..['placed_at'] = '${day}T11:42:00'
    ..['invoice'] = {
      'number': received ? 'INV-$number' : null,
      'status': status,
      'paid_at': received && method != 'cash' ? '${day}T11:44:00' : null,
      'payment_id': method == 'cash' ? null : 40 + id,
      'transaction_id': method == 'cash' ? null : 'TXN12345678$id',
      'provider': method == 'cash' ? null : 'payway',
    }
    ..['customer'] = {'name': 'Dara Sok', 'email': 'name@example.com'};
}

/// The five payments in the Figma frames.
List<Map<String, dynamic>> figmaInvoices() => [
  invoiceJson(),
  invoiceJson(
    id: 2,
    day: '2026-12-18',
    payment: 'pending',
    status: 'pending',
    total: 13,
    items: [('Jasmine rice', '🌾', 12)],
  ),
  invoiceJson(
    id: 3,
    day: '2026-12-15',
    method: 'card',
    payment: 'failed',
    status: 'failed',
    total: 5.6,
    items: [('Bok choy', '🥬', 1.6), ('Mango', '🥭', 3)],
  ),
  invoiceJson(
    id: 4,
    day: '2026-12-10',
    method: 'card',
    payment: 'refunded',
    status: 'refunded',
    total: 4.2,
    items: [('Red chili', '🌶️', 3.2)],
  ),
  invoiceJson(
    id: 5,
    day: '2026-12-02',
    method: 'cash',
    total: 10,
    items: [('Sweet mango', '🥭', 9)],
  ),
];

final _now = DateTime(2026, 12, 19, 11, 45);

void main() {
  late List<Map<String, dynamic>> invoices;
  late List<String> requests;
  var down = false;

  Finder labelled(String label) => find.byWidgetPredicate(
    (w) => w is Semantics && w.properties.label == label,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    invoices = figmaInvoices();
    requests = [];
    down = false;
    setUpAuth();
    CartStore.instance = CartStore();
    await AuthSession.instance.signIn(
      token: 'customer-token',
      user: const AuthUser(id: 7, name: 'Dara Sok'),
      remember: false,
    );
    Future<http.Response> answer(http.Request r) async {
      final path = r.url.path.split('/api/v1/').last;
      requests.add(path);
      if (down) return http.Response('{}', 500);
      final Object? data = switch (path) {
        'invoices' => invoices,
        'orders' => [orderJson()],
        _ when path.startsWith('invoices/') =>
          invoices
              .where((i) => i['id'] == int.parse(path.split('/').last))
              .firstOrNull,
        _ when path.startsWith('payway/payments/') => {
          'id': 42,
          'status': 'pending',
          'method': 'aba_khqr',
          'amount': 13,
          'expires_at': '2026-12-18T12:00:00',
        },
        _ => null,
      };
      return data == null
          ? http.Response('{}', 404)
          : http.Response.bytes(utf8.encode(jsonEncode({'data': data})), 200);
    }

    OrderApi.instance = OrderApi(client: MockClient(answer));
    PaywayApi.instance = PaywayApi(client: MockClient(answer));
  });

  tearDown(() async {
    await resetSession();
    CartStore.instance = CartStore();
    PaymentStatusScreen.catalog = CatalogApi.new;
  });

  /// Runs at the time of the Figma frames.
  void invoiceTest(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(name, (t) => withClock(Clock.fixed(_now), () => body(t)));

  Future<void> show(
    WidgetTester tester,
    Widget page, [
    Size size = largePhone,
  ]) async {
    usePhone(tester, size);
    await tester.pumpWidget(
      MaterialApp(theme: buildTheme(Brightness.light), home: page),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Invoice at(int i) => Invoice.fromJson(invoices[i]);

  group('Invoice History', () {
    invoiceTest('lists every payment with its state', (tester) async {
      await show(tester, const InvoiceHistoryScreen(), const Size(430, 1700));
      expect(find.text('INV-20261219-001'), findsOneWidget);
      expect(find.text('ORD-20261219-001'), findsOneWidget);
      expect(find.text('Sweet mango + 2 more'), findsOneWidget);
      expect(find.text('3 products'), findsOneWidget);
      expect(find.text('19 Dec 2026, ABA KHQR'), findsOneWidget);
      expect(find.text('2 Dec 2026, Cash'), findsOneWidget);
      expect(find.text('No invoice yet'), findsOneWidget);
      expect(find.text('No invoice'), findsOneWidget);
      for (final badge in ['PENDING', 'FAILED', 'REFUNDED']) {
        expect(find.text(badge), findsOneWidget, reason: badge);
      }
      expect(find.text('PAID'), findsNWidgets(2));
      expect(find.text('View status'), findsNWidgets(2));
      expect(find.text('PDF'), findsNWidgets(3));
      expect(find.text(r'$18.00'), findsOneWidget, reason: 'paid this year');
    });

    invoiceTest('status pills and search narrow the list', (tester) async {
      await show(tester, const InvoiceHistoryScreen());
      await tap(tester, labelled('Failed'));
      expect(find.text('ORD-20261215-003'), findsOneWidget);
      expect(find.text('ORD-20261219-001'), findsNothing);

      await tap(tester, labelled('All'));
      await tester.enterText(find.byType(TextField), 'CHILI');
      await tester.pumpAndSettle();
      expect(find.text('ORD-20261210-004'), findsOneWidget);
      expect(find.text('ORD-20261219-001'), findsNothing);

      await tester.enterText(find.byType(TextField), 'inv-20261210');
      await tester.pumpAndSettle();
      expect(find.text('ORD-20261210-004'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'nothing like this');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Clear filters'));
      expect(find.text('ORD-20261219-001'), findsOneWidget);
    });

    invoiceTest('the filter sheet counts, applies and clears', (tester) async {
      await show(tester, const InvoiceHistoryScreen());
      await tap(tester, labelled('Filters'));
      expect(labelled('Show 5 invoices'), findsOneWidget);

      await tap(tester, labelled('Last 7 days'));
      expect(labelled('Show 3 invoices'), findsOneWidget);
      await tap(tester, labelled('KHQR'));
      expect(labelled('Show 2 invoices'), findsOneWidget);
      await tap(tester, labelled('Custom dates'));
      expect(labelled('From, 1 Dec 2026'), findsOneWidget);
      expect(labelled('To, 19 Dec 2026'), findsOneWidget);
      await tap(tester, labelled('Cash'));
      await tap(tester, labelled('Show 1 invoice'));

      expect(find.text('ORD-20261202-005'), findsOneWidget);
      expect(find.text('ORD-20261219-001'), findsNothing);
      expect(labelled('Filters, on'), findsOneWidget);

      await tap(tester, labelled('Filters, on'));
      await tap(tester, labelled('Clear'));
      await tap(tester, labelled('Show 5 invoices'));
      expect(find.text('ORD-20261219-001'), findsOneWidget);
    });

    invoiceTest('View opens the invoice, or the status without one', (
      tester,
    ) async {
      await show(tester, const InvoiceHistoryScreen());
      await tap(tester, find.text('View').first);
      expect(find.byType(InvoiceScreen), findsOneWidget);
      await tap(tester, labelled('Back'));
      await tap(tester, find.text('View status').first);
      expect(find.text('Waiting for confirmation'), findsOneWidget);
    });

    invoiceTest('a failed load can be tried again', (tester) async {
      down = true;
      await show(tester, const InvoiceHistoryScreen());
      expect(find.text('Could not load your invoices'), findsOneWidget);
      down = false;
      await tap(tester, find.text('Try again'));
      expect(find.text('INV-20261219-001'), findsOneWidget);
    });

    invoiceTest('opens from Profile, and the tabs leave it', (tester) async {
      usePhone(tester);
      await tester.pumpWidget(FarmYerngApp(api: fakeApi()));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Profile'));
      await tap(tester, find.text('Invoices and payments'));
      expect(find.byType(InvoiceHistoryScreen), findsOneWidget);

      await tap(tester, find.text('Orders').last);
      expect(find.byType(InvoiceHistoryScreen), findsNothing);
      expect(find.byType(OrdersScreen), findsOneWidget);
      await tap(tester, find.text('Invoice history'));
      expect(find.byType(InvoiceHistoryScreen), findsOneWidget);
    });
  });

  group('Invoice', () {
    invoiceTest('shows what was paid and how', (tester) async {
      await show(tester, InvoiceScreen(invoice: at(0)));
      for (final text in [
        'PAYMENT INVOICE',
        'INV-20261219-001',
        '19 December 2026',
        'Dara Sok',
        'Street 271, Phnom Penh',
        'Home delivery',
        r'2 kg × $1.50',
        '32,800 KHR',
        '11:44',
        'Confirmed by ABA PayWay',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('Back to orders'), findsNothing);
    });

    invoiceTest('a cash invoice names no bank', (tester) async {
      await show(tester, InvoiceScreen(invoice: at(4)));
      expect(find.text('Cash on delivery'), findsOneWidget);
      expect(find.text('Confirmed by FarmYerng'), findsOneWidget);
      expect(find.text('Transaction ID'), findsNothing);
    });

    invoiceTest('saves, prints and shares a PDF, and copies the number', (
      tester,
    ) async {
      final files = <(String, String)>[];
      final (save, print, share) = (
        InvoiceFiles.save,
        InvoiceFiles.print,
        InvoiceFiles.share,
      );
      addTearDown(() {
        InvoiceFiles.save = save;
        InvoiceFiles.print = print;
        InvoiceFiles.share = share;
      });
      Future<bool> note(String how, Uint8List pdf, String name) async {
        expect(latin1.decode(pdf.sublist(0, 5)), '%PDF-');
        files.add((how, name));
        return true;
      }

      InvoiceFiles.save = (pdf, name) => note('save', pdf, name);
      InvoiceFiles.print = (pdf, name) => note('print', pdf, name);
      InvoiceFiles.share = (pdf, name, _) => note('share', pdf, name);
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );

      // Taking the pictures needs real time.
      Future<void> wait(int count) async {
        for (var i = 0; i < 100 && files.length < count; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 20));
        }
        await tester.pumpAndSettle();
      }

      await show(tester, InvoiceScreen(invoice: at(0)));
      await tester.tap(labelled('Download PDF'));
      await wait(1);
      expect(find.text('INV-20261219-001.pdf saved.'), findsOneWidget);
      await tester.tap(labelled('Print'));
      await wait(2);
      await tap(tester, labelled('Share'));
      expect(find.text('Download and share'), findsOneWidget);
      await tester.tap(find.text('Share via Telegram, email…'));
      await wait(3);
      expect(files, [
        ('save', 'INV-20261219-001.pdf'),
        ('print', 'INV-20261219-001.pdf'),
        ('share', 'INV-20261219-001.pdf'),
      ]);

      await tap(tester, labelled('Share'));
      await tap(tester, find.text('Copy invoice number'));
      expect(copied, 'INV-20261219-001');
    });
  });

  group('Payment status', () {
    invoiceTest('Refresh asks the bank, then shows the paid invoice', (
      tester,
    ) async {
      await show(tester, PaymentStatusScreen(invoice: at(1)));
      await tap(tester, labelled('Refresh status'));
      expect(
        requests,
        containsAllInOrder(['payway/payments/42', 'invoices/2']),
      );
      expect(find.text('The payment is not confirmed yet.'), findsOneWidget);

      invoices[1] = invoiceJson(id: 2, day: '2026-12-18', total: 13);
      await tap(tester, labelled('Refresh status'));
      expect(find.text('Payment complete'), findsOneWidget);
      await tap(tester, labelled('View invoice'));
      expect(find.text('INV-20261218-002'), findsOneWidget);
    });

    invoiceTest('cash on delivery has no bank to ask', (tester) async {
      final json = invoiceJson(
        method: 'cash',
        payment: 'unpaid',
        status: 'pending',
      );
      await show(tester, PaymentStatusScreen(invoice: Invoice.fromJson(json)));
      expect(find.text('Pay on delivery'), findsOneWidget);
      expect(labelled('Refresh status'), findsNothing);
    });

    invoiceTest('a failed payment says why and refills the cart', (
      tester,
    ) async {
      PaymentStatusScreen.catalog = fakeApi;
      final json = invoiceJson(payment: 'expired', status: 'failed');
      invoices = [json];
      usePhone(tester);
      await tester.pumpWidget(FarmYerngApp(api: fakeApi()));
      await tester.pumpAndSettle();
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  PaymentStatusScreen(invoice: Invoice.fromJson(json)),
            ),
          );
      await tester.pumpAndSettle();
      expect(find.text('Time to pay ran out'), findsOneWidget);
      await tap(tester, labelled('Try payment again'));
      expect(find.byType(PaymentStatusScreen), findsNothing);
      expect(find.byType(CartScreen), findsOneWidget);
      expect(CartStore.instance.quantityOf('1'), 2);
    });

    invoiceTest('a refund keeps its invoice', (tester) async {
      await show(tester, PaymentStatusScreen(invoice: at(3)));
      expect(find.text('Payment refunded'), findsOneWidget);
      expect(find.text('INV-20261210-004'), findsOneWidget);
    });
  });

  invoiceTest('Payment Successful! loads the invoice details', (tester) async {
    await show(
      tester,
      PaymentSuccessScreen(order: PlacedOrder.fromJson(invoices[0])),
    );
    expect(find.text('Payment Successful!'), findsOneWidget);
    expect(find.text('TXN123456781'), findsOneWidget);
    await tap(tester, labelled('View invoice'));
    expect(find.text('Your payment is complete.'), findsOneWidget);
    expect(labelled('Back to orders'), findsOneWidget);
  });

  group('Payment summary', () {
    PaymentSummary summary(SummaryPeriod p, [DateTime? now]) => PaymentSummary(
      [for (final i in invoices) Invoice.fromJson(i)],
      p,
      now ?? _now,
    );

    test('this week, from Sunday', () {
      final s = summary(SummaryPeriod.weekly);
      expect(s.range, '13 to 19 December 2026');
      expect(s.invoices, hasLength(3));
      expect(s.total(InvoiceStatus.paid), 8);
      expect(s.total(InvoiceStatus.pending), 13);
      expect(s.bars.map((b) => b.$2), [0, 0, 0, 0, 0, 0, 8]);
      expect(s.categories, {
        'Fruits': 3,
        'Vegetables': 1.6,
        'Rice and grains': 2.4,
        'Delivery fees': 1,
      });
    });

    test('this month, in weeks', () {
      final s = summary(SummaryPeriod.monthly);
      expect(s.range, '1 to 19 December 2026');
      expect(s.bars, [('1–7', 10), ('8–14', 0), ('15–19', 8)]);
      expect(s.count(InvoiceStatus.refunded), 1);
    });

    test('the last six months', () {
      final s = summary(SummaryPeriod.yearly);
      expect(s.range, 'July to December 2026');
      expect(s.bars.map((b) => b.$1), [
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
      ]);
      expect(s.bars.last.$2, 18);
    });

    test('across New Year', () {
      final now = DateTime(2027, 1, 2);
      expect(
        summary(SummaryPeriod.weekly, now).range,
        '27 December 2026 to 2 January 2027',
      );
      expect(
        summary(SummaryPeriod.yearly, now).range,
        'August 2026 to January 2027',
      );
      expect(summary(SummaryPeriod.yearly, now).bars[4], ('Dec', 18));
    });

    invoiceTest('the page switches period', (tester) async {
      await show(
        tester,
        PaymentSummaryScreen(invoices: [for (var i = 0; i < 5; i++) at(i)]),
        const Size(430, 1400),
      );
      expect(find.text('Monthly spending'), findsOneWidget);
      await tap(tester, labelled('Weekly'));
      expect(find.text('Daily spending'), findsOneWidget);
      expect(find.text('13 to 19 December 2026'), findsOneWidget);
    });
  });

  invoiceTest('every page fits a small phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final page in [
      const InvoiceHistoryScreen(),
      InvoiceScreen(invoice: at(0), afterPayment: true),
      for (var i = 0; i < 4; i++) PaymentStatusScreen(invoice: at(i)),
      PaymentSuccessScreen(order: PlacedOrder.fromJson(invoices[0])),
      PaymentSummaryScreen(invoices: [for (var i = 0; i < 5; i++) at(i)]),
    ]) {
      await show(
        tester,
        KeyedSubtree(key: UniqueKey(), child: page),
        smallPhone,
      );
      expect(tester.takeException(), isNull, reason: '$page');
    }
    await show(tester, const InvoiceHistoryScreen(), smallPhone);
    await tap(tester, labelled('Filters'));
    await tap(tester, labelled('Custom dates'));
    expect(tester.takeException(), isNull);
    expect(find.byType(InvoicePage), findsOneWidget);
  });
}
