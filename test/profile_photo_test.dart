import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/store.dart';

const png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
const student = {
  'id': 'a',
  'name': 'Elif Kaya',
  'department': 'Design',
  'year': '2',
  'color': 1,
  'bio': '',
  'photo_id': 'one',
};

void main() {
  tearDown(store.clearSession);

  testWidgets('creates a square thumbnail and rejects invalid files', (
    t,
  ) async {
    await t.runAsync(() async {
      final bytes = await profileThumbnail(base64Decode(png));
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, 192);
      expect(frame.image.height, 192);
      frame.image.dispose();
      codec.dispose();
      await expectLater(
        profileThumbnail(utf8.encode('invalid')),
        throwsA(isA<String>()),
      );
    });
  });

  test('shares photo requests only for the same picture and session', () async {
    final requests = <String>[];
    await http.runWithClient(
      () async {
        final first = store.profilePhoto('one');
        expect(store.profilePhoto('one'), same(first));
        expect(await first, base64Decode(png));
        await store.profilePhoto('two');
        store.clearSession();
        await store.profilePhoto('two');
        expect(requests, ['one', 'two', 'two']);
      },
      () => MockClient((request) async {
        final body = jsonDecode(request.body);
        expect(body['action'], 'profile_photo');
        requests.add(body['payload']['id']);
        return http.Response(jsonEncode({'data': png}), 200);
      }),
    );
  });

  testWidgets(
    'a seeded student with no photo has no portrait or reserved space',
    (t) async {
      final demo = {
        ...student,
        'id': '00000000-0000-4000-8000-000000000001',
        'name': 'Mohamed Salem',
        'photo_id': null,
      };
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                avatar(demo, padding: const EdgeInsets.only(right: 10)),
                const Text('Mohamed Salem'),
              ],
            ),
          ),
        ),
      );
      expect(find.byType(Image), findsNothing);
      expect(t.getTopLeft(find.text('Mohamed Salem')).dx, 0);
    },
  );

  testWidgets('a saved picture is fetched and used in the profile editor', (
    t,
  ) async {
    store.state = {
      'me': 'a',
      'profiles': [student],
    };
    await http.runWithClient(
      () async {
        await t.pumpWidget(const MaterialApp(home: ProfileForm(edit: true)));
        await t.pump();
        expect(find.text('Change photo'), findsOneWidget);
        final image = t.widget<Image>(find.byType(Image));
        expect((image.image as MemoryImage).bytes, base64Decode(png));
      },
      () => MockClient((request) async {
        final body = jsonDecode(request.body);
        expect(body['action'], 'profile_photo');
        expect(body['payload']['id'], 'one');
        return http.Response(jsonEncode({'data': png}), 200);
      }),
    );
  });

  testWidgets('missing and unavailable pictures leave no placeholder', (
    t,
  ) async {
    await http.runWithClient(() async {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                avatar({...student, 'photo_id': null}),
                avatar(student),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('EK'), findsNothing);
      expect(find.byType(Image), findsNothing);
      expect(t.takeException(), isNull);
    }, () => MockClient((_) async => http.Response('{"data":"%"}', 200)));
  });

  testWidgets('new profiles can add a photo without generated initials', (
    t,
  ) async {
    await t.pumpWidget(const MaterialApp(home: ProfileForm()));
    expect(find.byIcon(Icons.person_outline), findsNothing);
    expect(find.text('Add photo'), findsOneWidget);
    expect(find.text('Remove'), findsNothing);
    await t.enterText(find.byType(TextField).first, '  Elif  Kaya ');
    await t.pump();
    expect(find.text('EK'), findsNothing);
  });

  testWidgets('removal waits for save and sends the photo ID that was edited', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 900);
    t.view.devicePixelRatio = 1;
    store.state = {
      'me': 'a',
      'profiles': [student],
    };
    final writes = <RowData>[];
    await http.runWithClient(
      () async {
        await t.pumpWidget(const MaterialApp(home: ProfileForm(edit: true)));
        await t.pumpAndSettle();
        expect(find.text('Change photo'), findsOneWidget);
        await t.tap(find.text('Remove'));
        await t.pumpAndSettle();
        expect(find.text('Add photo'), findsOneWidget);
        expect(find.text('EK'), findsNothing);
        expect(writes, isEmpty);
        expect(store.profile('a')['photo_id'], 'one');
        await t.ensureVisible(find.text('Save profile'));
        await t.pumpAndSettle();
        await t.tap(find.text('Save profile'));
        await t.pumpAndSettle();
        expect(writes.single['action'], 'profile_with_photo');
        final payload = writes.single['payload'] as RowData;
        expect(payload['photo_id'], 'one');
        expect(payload, containsPair('photo', null));
        expect(store.profile('a')['photo_id'], isNull);
      },
      () => MockClient((request) async {
        final body = jsonDecode(request.body);
        if (body['action'] == 'profile_photo') {
          return http.Response('{"data":null}', 200);
        }
        if (body['action'] == 'state') {
          return http.Response(
            jsonEncode({
              'me': 'a',
              'profiles': [
                {...student, 'photo_id': null},
              ],
            }),
            200,
          );
        }
        writes.add(body);
        return http.Response('"a"', 200);
      }),
    );
  });
}
