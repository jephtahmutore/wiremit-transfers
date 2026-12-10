import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

/// An error from the API, carrying the server's own message (its "detail").
class ApiException implements Exception {
  const ApiException(this.statusCode, this.message);

  final int statusCode; // 0 means the server could not be reached
  final String message;

  @override
  String toString() => message;
}

/// Talks to the Wiremit transfers API.
///
/// The address comes from --dart-define=API_URL=..., for example
/// http://10.0.2.2:8000 on the Android emulator.
class WiremitApi {
  WiremitApi({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        baseUrl = baseUrl ?? const String.fromEnvironment('API_URL', defaultValue: 'http://localhost:8000');

  final http.Client _client;
  final String baseUrl;

  static const _jsonHeaders = {'Content-Type': 'application/json'};

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$baseUrl$path').replace(queryParameters: query);

  Future<List<Customer>> customers() async {
    final list = await _send(_client.get(_uri('/customers'))) as List<dynamic>;
    return list.map((json) => Customer.fromJson(json as Map<String, dynamic>)).toList();
  }

  Future<List<Recipient>> recipients(int customerId) async {
    final list = await _send(_client.get(_uri('/customers/$customerId/recipients'))) as List<dynamic>;
    return list.map((json) => Recipient.fromJson(json as Map<String, dynamic>)).toList();
  }

  Future<List<Transfer>> transfers(int customerId, {String? status}) async {
    final query = status == null ? null : {'status': status};
    final list = await _send(_client.get(_uri('/customers/$customerId/transfers', query))) as List<dynamic>;
    return list.map((json) => Transfer.fromJson(json as Map<String, dynamic>)).toList();
  }

  Future<FeeQuote> quote(String amount) async {
    final json = await _send(_client.get(_uri('/fees', {'amount': amount})));
    return FeeQuote.fromJson(json as Map<String, dynamic>);
  }

  Future<Transfer> createTransfer({required int customerId, required int recipientId, required String amount}) async {
    // The amount goes as a string ("100.50") so it is never turned into a float.
    final body = jsonEncode({'customerId': customerId, 'recipientId': recipientId, 'amount': amount});
    final json = await _send(_client.post(_uri('/transfers'), headers: _jsonHeaders, body: body));
    return Transfer.fromJson(json as Map<String, dynamic>);
  }

  Future<Transfer> cancelTransfer(int transferId) async {
    final json = await _send(_client.patch(_uri('/transfers/$transferId/cancel')));
    return Transfer.fromJson(json as Map<String, dynamic>);
  }

  /// Waits for a request, turns errors into [ApiException] and returns the decoded JSON.
  Future<dynamic> _send(Future<http.Response> request) async {
    final response = await _reach(request);
    final dynamic json = response.body.isEmpty ? null : jsonDecode(response.body);
    if (response.statusCode >= 400) {
      final detail = json is Map<String, dynamic> ? json['detail'] : null;
      throw ApiException(response.statusCode, detail is String ? detail : 'Request failed (${response.statusCode})');
    }
    return json;
  }

  /// No connection, wrong address, server down: one clear message instead of a crash.
  Future<http.Response> _reach(Future<http.Response> request) async {
    try {
      return await request;
    } catch (_) {
      throw ApiException(0, 'Could not reach the server at $baseUrl');
    }
  }
}
