import 'dart:convert';
import 'dart:io';
import 'package:postgres/postgres.dart';

String student(int n) => '00000000-0000-4000-8000-00000000000$n';
final pool = Pool.withEndpoints([
  Endpoint(
    host: '127.0.0.1',
    port: int.parse(Platform.environment['PGPORT']!),
    database: 'postgres',
    username: 'postgres',
    password: Platform.environment['PGPASSWORD'],
  ),
], settings: PoolSettings(sslMode: SslMode.disable, maxConnectionCount: 8));

Future<dynamic> rpc(int n, String action, Map payload) =>
    pool.runTx((tx) async {
      if (n < 1 || n > 6) throw ArgumentError('Invalid demo account');
      await tx.execute('set local role authenticated');
      await tx.execute(
        r"select set_config('request.jwt.claim.sub',$1,true)",
        parameters: [student(n)],
      );
      final rows = await tx.execute(
        r'select public.skillmate($1,$2::text::jsonb)::text',
        parameters: [action, jsonEncode(payload)],
      );
      return jsonDecode(rows.first.first as String);
    });
