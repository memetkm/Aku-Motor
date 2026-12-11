import 'dart:convert';
import 'dart:io'
    show HttpClient, HttpClientRequest, HttpClientResponse, HttpHeaders;

class ApiResponse {
  const ApiResponse({
    required this.statusCode,
    required this.body,
  });

  final int statusCode;
  final String body;

  bool get isSuccess => statusCode >= 200 && statusCode < 300;
}

class ApiException implements Exception {
  const ApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => 'ApiException ($statusCode): $message';
}

abstract interface class ApiClient {
  Future<ApiResponse> get(String path);
  Future<ApiResponse> post(String path, {Map<String, dynamic>? body});
  Future<ApiResponse> put(String path, {Map<String, dynamic>? body});
  Future<ApiResponse> delete(String path);
}

class StandardApiClient implements ApiClient {
  StandardApiClient({
    String? baseUrl,
    HttpClient? httpClient,
    Duration timeout = const Duration(seconds: 15),
  })  : baseUrl = baseUrl ?? 'http://localhost:3000/api',
        _client = httpClient ?? HttpClient(),
        _timeout = timeout;

  final String baseUrl;
  final HttpClient _client;
  final Duration _timeout;

  @override
  Future<ApiResponse> get(String path) => _sendRequest(_client.getUrl, path);

  @override
  Future<ApiResponse> post(String path, {Map<String, dynamic>? body}) =>
      _sendRequest(_client.postUrl, path, body: body);

  @override
  Future<ApiResponse> put(String path, {Map<String, dynamic>? body}) =>
      _sendRequest(_client.putUrl, path, body: body);

  @override
  Future<ApiResponse> delete(String path) =>
      _sendRequest(_client.deleteUrl, path);

  /// Executes an HTTP request with shared JSON headers and timeout handling.
  Future<ApiResponse> _sendRequest(
    Future<HttpClientRequest> Function(Uri url) openRequest,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final request = await openRequest(uri).timeout(_timeout);
    request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
    if (body != null) {
      request.write(jsonEncode(body));
    }
    final response = await request.close().timeout(_timeout);
    final responseBody = await _readResponseBody(response).timeout(_timeout);
    return ApiResponse(statusCode: response.statusCode, body: responseBody);
  }

  Future<String> _readResponseBody(HttpClientResponse response) async {
    return response.transform(utf8.decoder).join();
  }
}

