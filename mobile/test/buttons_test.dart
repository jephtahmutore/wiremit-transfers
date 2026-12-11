// Taps every button in the app and checks that each one does its job,
// against a fake API server that remembers changes (cancels and new transfers).

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wiremit_transfers/api.dart';
import 'package:wiremit_transfers/main.dart';
import 'package:wiremit_transfers/widgets.dart';

class FakeServer {
  final requests = <String>[];
  final transfers = <Map<String, Object>>[
    _transfer(1, 1, 1, 'Nyasha Moyo', '100.00', '3.00', 'PAID', '2026-12-10T18:00:00+02:00'),
    _transfer(2, 1, 2, 'Tatenda Moyo', '50.00', '2.00', 'PENDING', '2026-12-10T19:00:00+02:00'),
    _transfer(3, 2, 3, 'Kudzai Chikwanha', '500.00', '15.00', 'PENDING', '2026-12-10T20:00:00+02:00'),
  ];
  Map<String, Object>? lastPostBody;

  static Map<String, Object> _transfer(int id, int customer, int recipient, String name, String amount, String fee,
          String status, String at) =>
      {
        'id': id, 'customerId': customer, 'recipientId': recipient, 'recipientName': name,
        'amount': amount, 'fee': fee,
        'total': ((double.parse(amount) + double.parse(fee))).toStringAsFixed(2),
        'status': status, 'createdAt': at, 'updatedAt': at,
      };

  static String _fee(String amount) {
    final cents = (double.parse(amount) * 100).round();
    final fee = (cents * 3 / 100).round();
    return ((fee < 200 ? 200 : fee) / 100).toStringAsFixed(2);
  }

  http.Response _json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

  late final client = MockClient((request) async {
    final path = request.url.path;
    requests.add('${request.method} $path${request.url.hasQuery ? '?${request.url.query}' : ''}');

    if (request.method == 'GET' && path == '/customers') {
      return _json([
        {'id': 1, 'fullName': 'Tendai Moyo', 'email': 't@example.com'},
        {'id': 2, 'fullName': 'Rutendo Chikwanha', 'email': 'r@example.com'},
      ]);
    }
    final transfersOf = RegExp(r'^/customers/(\d+)/transfers$').firstMatch(path);
    if (transfersOf != null) {
      final id = int.parse(transfersOf.group(1)!);
      final status = request.url.queryParameters['status'];
      final list = transfers.where((t) => t['customerId'] == id && (status == null || t['status'] == status)).toList()
        ..sort((a, b) => (b['id'] as int).compareTo(a['id'] as int));
      return _json(list);
    }
    if (path == '/customers/1/recipients') {
      return _json([
        {'id': 1, 'customerId': 1, 'fullName': 'Nyasha Moyo', 'phone': '+263780000001', 'country': 'ZW'},
        {'id': 2, 'customerId': 1, 'fullName': 'Tatenda Moyo', 'phone': '+263780000002', 'country': 'ZW'},
      ]);
    }
    if (path == '/fees') {
      final amount = request.url.queryParameters['amount']!;
      final value = double.tryParse(amount);
      if (value == null || value < 10 || value > 1000) {
        return _json({'detail': 'amount must be between USD 10.00 and USD 1,000.00'}, 400);
      }
      final fee = _fee(amount);
      return _json({
        'amount': value.toStringAsFixed(2),
        'fee': fee,
        'total': (value + double.parse(fee)).toStringAsFixed(2),
      });
    }
    if (request.method == 'POST' && path == '/transfers') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      lastPostBody = body.cast<String, Object>();
      final names = {1: 'Nyasha Moyo', 2: 'Tatenda Moyo'};
      final amount = double.parse(body['amount'] as String).toStringAsFixed(2);
      final created = _transfer(transfers.length + 1, body['customerId'] as int, body['recipientId'] as int,
          names[body['recipientId']]!, amount, _fee(amount), 'PENDING', '2026-12-10T22:00:00+02:00');
      transfers.add(created);
      return _json(created, 201);
    }
    final cancel = RegExp(r'^/transfers/(\d+)/cancel$').firstMatch(path);
    if (request.method == 'PATCH' && cancel != null) {
      final t = transfers.firstWhere((t) => t['id'] == int.parse(cancel.group(1)!));
      if (t['status'] != 'PENDING') {
        return _json({'detail': 'Transfer ${t['id']} is ${t['status']}; only PENDING transfers can be cancelled'}, 409);
      }
      t['status'] = 'CANCELLED';
      return _json(t);
    }
    return _json({'detail': 'Not found'}, 404);
  });
}

Future<FakeServer> startApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 2600); // a tall phone: 600 x 1300
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  final server = FakeServer();
  await tester.pumpWidget(WiremitApp(api: WiremitApi(client: server.client, baseUrl: 'http://test')));
  await tester.pumpAndSettle();
  return server;
}

/// Lets a snackbar finish, so no timer is left running when the test ends.
Future<void> waitForSnackBar(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

String cardName(WidgetTester tester) {
  final card = find.byType(WalletCard);
  return (tester.widget<WalletCard>(card)).customer.fullName;
}

void main() {
  testWidgets('Switch button and tapping the card change customer', (tester) async {
    await startApp(tester);
    expect(cardName(tester), 'Tendai Moyo');

    await tester.tap(find.widgetWithText(RoundAction, 'Switch'));
    await tester.pumpAndSettle();
    expect(cardName(tester), 'Rutendo Chikwanha');

    await tester.tap(find.byType(WalletCard));
    await tester.pumpAndSettle();
    expect(cardName(tester), 'Tendai Moyo');
  });

  testWidgets('swiping the card changes customer', (tester) async {
    await startApp(tester);
    await tester.fling(find.byType(WalletCard), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(cardName(tester), 'Rutendo Chikwanha');
  });

  testWidgets('Pending button filters the list to PENDING', (tester) async {
    final server = await startApp(tester);
    await tester.tap(find.widgetWithText(RoundAction, 'Pending'));
    await tester.pumpAndSettle();

    expect(server.requests, contains('GET /customers/1/transfers?status=PENDING'));
    expect(find.text('Tatenda Moyo'), findsOneWidget);
    expect(find.text('Nyasha Moyo'), findsNothing);
  });

  testWidgets('every filter button asks for its status, and All shows everything', (tester) async {
    final server = await startApp(tester);
    // UX-13: the filter row has four buttons; there is no Cancelled button.
    expect(find.byKey(const ValueKey('filter-CANCELLED')), findsNothing);
    for (final status in ['PENDING', 'PAID', 'FAILED']) {
      await tester.tap(find.byKey(ValueKey('filter-$status')));
      await tester.pumpAndSettle();
      expect(server.requests, contains('GET /customers/1/transfers?status=$status'));
    }
    expect(find.text('No transfers'), findsOneWidget); // customer 1 has no failed transfers

    await tester.tap(find.byKey(const ValueKey('filter-ALL')));
    await tester.pumpAndSettle();
    expect(find.text('Nyasha Moyo'), findsOneWidget);
    expect(find.text('Tatenda Moyo'), findsOneWidget);
  });

  testWidgets('Refresh button and the bar refresh button reload the transfers', (tester) async {
    final server = await startApp(tester);
    final before = server.requests.where((r) => r == 'GET /customers/1/transfers').length;

    await tester.tap(find.widgetWithText(RoundAction, 'Refresh'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    final after = server.requests.where((r) => r == 'GET /customers/1/transfers').length;
    expect(after, before + 2);
  });

  testWidgets('Keep it closes the cancel sheet without cancelling', (tester) async {
    final server = await startApp(tester);
    await tester.tap(find.text('Tatenda Moyo'));
    await tester.pumpAndSettle();
    expect(find.text('Cancel this transfer?'), findsOneWidget);

    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect(find.text('Cancel this transfer?'), findsNothing);
    expect(server.requests.where((r) => r.startsWith('PATCH')), isEmpty);
  });

  testWidgets('Cancel transfer cancels a PENDING transfer', (tester) async {
    final server = await startApp(tester);
    await tester.tap(find.text('Tatenda Moyo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel transfer'));
    await tester.pumpAndSettle();

    expect(server.requests, contains('PATCH /transfers/2/cancel'));
    expect(find.text('Transfer 2 cancelled'), findsOneWidget);
    expect(find.text('CANCELLED'), findsOneWidget);
    await waitForSnackBar(tester);
  });

  testWidgets('PAID transfers do nothing when tapped', (tester) async {
    await startApp(tester);
    await tester.tap(find.text('Nyasha Moyo'));
    await tester.pumpAndSettle();
    expect(find.text('Cancel this transfer?'), findsNothing);
  });

  testWidgets('plus button opens Send money and Back returns', (tester) async {
    await startApp(tester);
    await tester.tap(find.byTooltip('New transfer').first);
    await tester.pumpAndSettle();
    expect(find.text('From Tendai Moyo'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('RECENT TRANSFERS'), findsOneWidget);
  });

  testWidgets('the bar send button opens Send money', (tester) async {
    await startApp(tester);
    await tester.tap(find.byTooltip('New transfer').last);
    await tester.pumpAndSettle();
    expect(find.text('From Tendai Moyo'), findsOneWidget);
  });

  testWidgets('full send: pick recipient, quick amount, send, back to transfers', (tester) async {
    final server = await startApp(tester);
    await tester.tap(find.widgetWithText(RoundAction, 'Send money'));
    await tester.pumpAndSettle();

    // Send stays off until there is a fee quote.
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(server.requests.where((r) => r.startsWith('POST')), isEmpty);

    await tester.tap(find.text('Tatenda Moyo'));
    await tester.pumpAndSettle();
    for (final quick in ['50', '100', '500', '250']) {
      await tester.tap(find.text('USD $quick'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
    }
    expect(server.requests, contains('GET /fees?amount=250'));
    expect(find.text('Send USD 257.50'), findsOneWidget);

    await tester.tap(find.text('Send USD 257.50'));
    await tester.pumpAndSettle();
    expect(server.lastPostBody, {'customerId': 1, 'recipientId': 2, 'amount': '250'});
    expect(find.text('Money on its way'), findsOneWidget);

    await tester.tap(find.text('Back to transfers'));
    await tester.pumpAndSettle();
    expect(find.text('RECENT TRANSFERS'), findsOneWidget);
    expect(find.text('USD 257.50'), findsWidgets); // the new transfer is in the list
  });

  testWidgets('typing a bad amount shows the server message and Send stays off', (tester) async {
    final server = await startApp(tester);
    await tester.tap(find.widgetWithText(RoundAction, 'Send money'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '5');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('amount must be between USD 10.00 and USD 1,000.00'), findsOneWidget);

    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(server.requests.where((r) => r.startsWith('POST')), isEmpty);
  });
}
