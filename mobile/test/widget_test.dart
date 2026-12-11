import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wiremit_transfers/api.dart';
import 'package:wiremit_transfers/main.dart';

// A fake API server, so the screens can be tested without a real backend.
final _transfers = [
  {
    'id': 2, 'customerId': 1, 'recipientId': 2, 'recipientName': 'Tatenda Moyo',
    'amount': '50.00', 'fee': '2.00', 'total': '52.00', 'status': 'PENDING',
    'createdAt': '2026-12-10T21:00:00+02:00', 'updatedAt': '2026-12-10T21:00:00+02:00',
  },
  {
    'id': 1, 'customerId': 1, 'recipientId': 1, 'recipientName': 'Nyasha Moyo',
    'amount': '100.00', 'fee': '3.00', 'total': '103.00', 'status': 'PAID',
    'createdAt': '2026-12-10T20:00:00+02:00', 'updatedAt': '2026-12-10T20:00:00+02:00',
  },
];

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

MockClient _fakeServer() => MockClient((request) async {
      switch (request.url.path) {
        case '/customers':
          return _json([
            {'id': 1, 'fullName': 'Tendai Moyo', 'email': 'tendai.moyo@example.com'},
            {'id': 2, 'fullName': 'Rutendo Chikwanha', 'email': 'rutendo.chikwanha@example.com'},
          ]);
        case '/customers/2/transfers':
          return _json([]);
        case '/customers/1/recipients':
          return _json([
            {'id': 1, 'customerId': 1, 'fullName': 'Nyasha Moyo', 'phone': '+263780000001', 'country': 'ZW'},
          ]);
        case '/fees':
          final quotes = {
            '250': {'amount': '250.00', 'fee': '7.50', 'total': '257.50'},
          };
          final quote = quotes[request.url.queryParameters['amount']];
          return quote != null
              ? _json(quote)
              : _json({'detail': 'amount must be between USD 10.00 and USD 1,000.00'}, 400);
        case '/customers/1/transfers':
          final status = request.url.queryParameters['status'];
          return _json(_transfers.where((t) => status == null || t['status'] == status).toList());
      }
      return _json({'detail': 'Not found'}, 404);
    });

Future<void> _startApp(WidgetTester tester) async {
  // A tall phone-shaped screen (600 x 1200), so every section is on screen.
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(WiremitApp(api: WiremitApi(client: _fakeServer(), baseUrl: 'http://test')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets("shows the first customer's transfers", (tester) async {
    await _startApp(tester);

    expect(find.text('Tendai Moyo'), findsWidgets);
    expect(find.text('Nyasha Moyo'), findsOneWidget);
    expect(find.text('Tatenda Moyo'), findsOneWidget);
    expect(find.text('USD 103.00'), findsWidgets); // the card and the Paid row of the breakdown
  });

  testWidgets('the status filter shows only matching transfers', (tester) async {
    await _startApp(tester);

    await tester.tap(find.byKey(const ValueKey('filter-PAID')));
    await tester.pumpAndSettle();

    expect(find.text('Nyasha Moyo'), findsOneWidget);
    expect(find.text('Tatenda Moyo'), findsNothing);
  });

  testWidgets('send money shows the fee from the server as you type', (tester) async {
    await _startApp(tester);
    await tester.tap(find.text('Send money'));
    await tester.pumpAndSettle();

    expect(find.text('From Tendai Moyo'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '250');
    await tester.pump(const Duration(milliseconds: 500)); // wait out the typing delay
    await tester.pumpAndSettle();

    expect(find.text('USD 7.50'), findsOneWidget);
    expect(find.text('USD 257.50'), findsWidgets); // the fee card and the pinned send bar
  });

  testWidgets("send money shows the server's message for a bad amount", (tester) async {
    await _startApp(tester);
    await tester.tap(find.text('Send money'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '5');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('amount must be between USD 10.00 and USD 1,000.00'), findsOneWidget);
  });

  testWidgets('quick amount buttons fill in the amount and fetch the fee', (tester) async {
    await _startApp(tester);
    await tester.tap(find.text('Send money'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('USD 250'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('USD 257.50'), findsWidgets); // the fee card and the pinned send bar
    expect(find.text('Send USD 257.50'), findsOneWidget);
  });

  testWidgets('tapping the card switches to the next customer', (tester) async {
    await _startApp(tester);
    expect(find.text('Rutendo Chikwanha'), findsNothing);

    await tester.tap(find.text('Tendai Moyo'));
    await tester.pumpAndSettle();

    expect(find.text('Rutendo Chikwanha'), findsOneWidget);
  });
}
