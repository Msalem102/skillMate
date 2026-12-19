// Only localhost. This development adapter deliberately permits switching fixtures.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:postgres/postgres.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_static/shelf_static.dart';
import 'database.dart';

// Four 400,000-byte images take 533,336 Base64 bytes each. Allow room for
// the offer fields and JSON envelope without buffering an unbounded stream.
const maxRequestBytes = 4 * 533336 + 64 * 1024;
const jsonHeaders = {
  'content-type': 'application/json',
  'cache-control': 'no-store',
};

Response failure(int status, String message) => Response(
  status,
  body: jsonEncode({'error': message}),
  headers: jsonHeaders,
);

// Cancelling the incoming stream closes the socket before Shelf can send
// the 413. Stop collecting bytes and let dart:io close it after responding.
Future<Uint8List?> readBody(Request request) {
  final result = Completer<Uint8List?>();
  final bytes = BytesBuilder(copy: false);
  if ((request.contentLength ?? 0) > maxRequestBytes) result.complete(null);
  request.read().listen(
    (chunk) {
      if (result.isCompleted) return;
      if (chunk.length > maxRequestBytes - bytes.length) {
        result.complete(null);
      } else {
        bytes.add(chunk);
      }
    },
    onDone: () {
      if (!result.isCompleted) result.complete(bytes.takeBytes());
    },
    onError: (Object _) {
      if (!result.isCompleted) result.completeError(const FormatException());
    },
  );
  return result.future;
}

Future<Response> handleRpc(Request request) async {
  final Object? data;
  try {
    if (request.method != 'POST' || request.mimeType != 'application/json') {
      return failure(400, 'Expected a JSON POST request.');
    }
    final bytes = await readBody(request);
    if (bytes == null) return failure(413, 'Demo request too large.');
    data = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    return failure(400, 'Invalid demo request.');
  }
  if (data case {
    'student': int n,
    'action': String action,
    'payload': Map<String, dynamic> payload,
  } when n >= 1 && n <= 6 && action.trim().isNotEmpty) {
    try {
      final result = await rpc(n, action, payload);
      return Response.ok(jsonEncode(result), headers: jsonHeaders);
    } on ServerException catch (e) {
      if (e.code == 'P0001') return failure(400, e.message);
      // SQL data exceptions and constraint violations are input errors.
      if (e.code?.startsWith('22') == true ||
          e.code?.startsWith('23') == true) {
        return failure(400, 'Check the fields or refresh and try again.');
      }
      return unavailable();
    } on PgException {
      return unavailable();
    } on SocketException {
      return unavailable();
    } on TimeoutException {
      return unavailable();
    } catch (_) {
      return failure(500, 'The demo could not complete the request.');
    }
  }
  return failure(400, 'Invalid demo request.');
}

Response unavailable() =>
    failure(503, 'Demo database unavailable. Try again later.');

Future<void> main(List<String> args) async {
  final web = args.contains('--rpc-only')
      ? null
      : createStaticHandler('../build/web', defaultDocument: 'index.html');
  final server = await io.serve(
    (Request r) async {
      if (!['127.0.0.1', 'localhost'].contains(r.requestedUri.host)) {
        return failure(403, 'Local only');
      }
      if (r.url.path == 'rpc') return handleRpc(r);
      return web == null ? Response.notFound('Not found') : web(r);
    },
    InternetAddress.loopbackIPv4,
    int.parse(Platform.environment['PORT'] ?? '8787'),
  );
  stdout.writeln('Open http://127.0.0.1:${server.port}/ • local fixtures only');
}
