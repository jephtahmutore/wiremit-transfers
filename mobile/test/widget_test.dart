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
          ]);
        case '/customers/1/transfers':
          final status = request.url.queryParameters['status'];
          return _json(_transfers.where((t) => status == null || t['status'] == status).toList());
      }
      return _json({'detail': 'Not found'}, 404);
    });

Future<void> _startApp(WidgetTester tester) async {
  await tester.pumpWidget(WiremitApp(api: WiremitApi(client: _fakeServer(), baseUrl: 'http://test')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets("shows the first customer's transfers", (tester) async {
    await _startApp(tester);

    expect(find.text('Tendai Moyo'), findsWidgets);
    expect(find.text('Nyasha Moyo'), findsOneWidget);
    expect(find.text('Tatenda Moyo'), findsOneWidget);
    expect(find.text('USD 103.00'), findsOneWidget);
  });

  testWidgets('the status filter shows only matching transfers', (tester) async {
    await _startApp(tester);

    await tester.tap(find.widgetWithText(ChoiceChip, 'PAID'));
    await tester.pumpAndSettle();

    expect(find.text('Nyasha Moyo'), findsOneWidget);
    expect(find.text('Tatenda Moyo'), findsNothing);
  });
}
