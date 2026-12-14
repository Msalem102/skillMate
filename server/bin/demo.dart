// Only localhost. This development adapter deliberately permits switching fixtures.
import 'dart:convert';
import 'dart:io';
import 'package:postgres/postgres.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_static/shelf_static.dart';
import 'database.dart';

Future<void> main() async {
  final web = createStaticHandler(
    '../build/web',
    defaultDocument: 'index.html',
  );
  const json = {
    'content-type': 'application/json',
    'cache-control': 'no-store',
  };
  final server = await io.serve(
    (Request r) async {
      if (!['127.0.0.1', 'localhost'].contains(r.requestedUri.host)) {
        return Response.forbidden('Local only');
      }
      if (r.url.path != 'rpc') return web(r);
      if (r.method != 'POST' ||
          r.headers['content-type']?.split(';').first != 'application/json') {
        return Response.badRequest();
      }
      try {
        final data = jsonDecode(await r.readAsString());
        final result = await rpc(
          data['student'],
          data['action'],
          data['payload'],
        );
        return Response.ok(jsonEncode(result), headers: json);
      } on ServerException catch (e) {
        return Response(
          400,
          body: jsonEncode({
            'error': e.code == 'P0001'
                ? e.message
                : 'Check the fields or refresh and try again.',
          }),
          headers: json,
        );
      } catch (_) {
        return Response.badRequest(body: 'Invalid demo request');
      }
    },
    InternetAddress.loopbackIPv4,
    int.parse(Platform.environment['PORT'] ?? '8787'),
  );
  stdout.writeln('Open http://127.0.0.1:${server.port}/ • local fixtures only');
}
