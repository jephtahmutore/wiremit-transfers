import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wiremit_transfers/api.dart';

void main() {
  test('createTransfer sends the amount as a string and reads the reply', () async {
    late Map<String, dynamic> sent;
    final api = WiremitApi(
      baseUrl: 'http://test',
      client: MockClient((request) async {
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'id': 13, 'customerId': 1, 'recipientId': 1, 'recipientName': 'Nyasha Moyo',
            'amount': '250.00', 'fee': '7.50', 'total': '257.50', 'status': 'PENDING',
            'createdAt': '2026-12-10T22:00:00+02:00', 'updatedAt': '2026-12-10T22:00:00+02:00',
          }),
          201,
        );
      }),
    );

    final transfer = await api.createTransfer(customerId: 1, recipientId: 1, amount: '250.00');

    expect(sent, {'customerId': 1, 'recipientId': 1, 'amount': '250.00'});
    expect(transfer.total, '257.50');
    expect(transfer.isPending, isTrue);
  });

  test("an error carries the server's message", () async {
    final api = WiremitApi(
      baseUrl: 'http://test',
      client: MockClient((request) async => http.Response(
            jsonEncode({'detail': 'Transfer 1 is PAID; only PENDING transfers can be cancelled'}),
            409,
          )),
    );

    expect(
      () => api.cancelTransfer(1),
      throwsA(isA<ApiException>()
          .having((e) => e.statusCode, 'statusCode', 409)
          .having((e) => e.message, 'message', contains('only PENDING'))),
    );
  });

  test('an unreachable server gives a clear message', () async {
    final api = WiremitApi(
      baseUrl: 'http://test',
      client: MockClient((request) async => throw http.ClientException('connection refused')),
    );

    expect(
      () => api.customers(),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 0)),
    );
  });
}
