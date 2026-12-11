import 'dart:async';
import 'dart:io';

import 'package:aku_motor/core/network/api_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('StandardApiClient menerapkan timeout ketika server tidak merespons', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    server.listen((request) {
      // Intentionally do not close response to simulate hung server
    });

    final client = StandardApiClient(
      baseUrl: 'http://127.0.0.1:${server.port}',
      timeout: const Duration(milliseconds: 120),
    );

    await expectLater(
      client.get('/motors'),
      throwsA(isA<TimeoutException>()),
    );
  });

  test('StandardApiClient mengirim request melalui helper terpadu dan membaca body', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    server.listen((request) async {
      request.response.statusCode = 200;
      request.response.write('[{"Id": 1}]');
      await request.response.close();
    });

    final client = StandardApiClient(
      baseUrl: 'http://127.0.0.1:${server.port}',
      timeout: const Duration(seconds: 2),
    );

    final response = await client.get('/motors');
    expect(response.isSuccess, isTrue);
    expect(response.statusCode, 200);
    expect(response.body, '[{"Id": 1}]');
  });
}
