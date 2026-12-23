import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/store.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Memory implements GotrueAsyncStorage {
  final values = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => values[key];
  @override
  Future<void> removeItem({required String key}) async => values.remove(key);
  @override
  Future<void> setItem({required String key, required String value}) async =>
      values[key] = value;
}

const user = {'id': 'student', 'email': 'alex@example.com'};
const session = {
  'user': user,
  'access_token': 'test-session',
  'token_type': 'bearer',
  'refresh_token': 'test-refresh',
  'expires_in': 3600,
};

Future<void> openSignup(
  WidgetTester tester, {
  bool returning = false,
  bool deliveryFails = false,
  String? shortcut,
}) async {
  late SupabaseClient client;
  await tester.runAsync(() async {
    client = SupabaseClient(
      'https://example.invalid',
      'test-key',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: _Memory(),
      ),
      httpClient: MockClient((request) async {
        http.Response reply(Object data, [int status = 200]) => http.Response(
          jsonEncode(data),
          status,
          request: request,
          headers: {'content-type': 'application/json'},
        );
        if (request.url.path == '/auth/v1/logout') return reply({});
        final body = jsonDecode(request.body);
        switch (request.url.path) {
          case '/auth/v1/signup':
            expect(body['email'], user['email']);
            expect(body['password'], 'my-test-password');
            if (deliveryFails) {
              return reply({'msg': 'Error sending confirmation email'}, 500);
            }
            return reply(user);
          case '/auth/v1/resend':
            expect(body['type'], 'signup');
            expect(body['email'], user['email']);
            return reply({});
          case '/auth/v1/verify':
            expect(body['type'], 'email');
            expect(body['email'], user['email']);
            if (body['token'] != '012345') {
              return reply({'msg': 'Invalid code', 'code': 'otp_expired'}, 403);
            }
            return reply(session);
          case '/auth/v1/token':
            if (request.url.queryParameters['grant_type'] == 'pkce') {
              expect(body['auth_code'], 'test-google-code');
              expect(body['code_verifier'], isNotEmpty);
            } else {
              expect(body['password'], 'my-test-password');
              expect(body['email'], user['email']);
            }
            return reply(session);
          case '/rest/v1/rpc/skillmate':
            expect(request.headers['Authorization'], 'Bearer test-session');
            expect(body['action'], 'state');
            return reply({
              'me': user['id'],
              if (returning) ...{
                'wallet': {'available': 0, 'held': 0},
                'profiles': [
                  {
                    ...user,
                    'name': 'Alex',
                    'department': 'Design',
                    'year': '1',
                    'completed': 0,
                    'color': 0,
                    'bio': '',
                  },
                ],
              },
            });
          default:
            fail('Unexpected request ${request.url.path}');
        }
      }),
    );
  });
  store.client = client;
  addTearDown(() async {
    store.clearSession();
    store.client = null;
    await client.dispose();
  });
  final fonts = FontLoader('Poppins')
    ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Poppins-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Poppins-Bold.ttf'));
  await tester.runAsync(fonts.load);
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(const SkillMate());
  await tester.pump(const Duration(seconds: 2));
  await tester.pump(const Duration(milliseconds: 400));
  if (shortcut != null) {
    await tester.tap(find.text(shortcut));
  } else {
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Get Started'));
  }
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.tap(find.text(label));
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 5),
  );
}

Future<void> credentials(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).first, user['email']!);
  await tester.enterText(find.byType(TextField).last, 'my-test-password');
}

void main() {
  for (final label in ['Skip', 'I already have an account']) {
    testWidgets('intro shortcut opens sign in with $label', (tester) async {
      await openSignup(tester, shortcut: label);
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('Sign in'), findsOneWidget);
    });
  }

  testWidgets(
    'personal signup requires a valid email code before profile setup',
    (tester) async {
      await openSignup(tester);
      await credentials(tester);
      await tap(tester, 'Create account');
      expect(find.text('Check your email'), findsOneWidget);
      expect(store.me, isNull);
      await tester.enterText(find.byType(TextField), '999999');
      await tap(tester, 'Verify and continue');
      expect(find.text('Invalid code'), findsOneWidget);
      expect(store.me, isNull);
      await tap(tester, 'Resend code');
      expect(find.text('Check your inbox for a new code.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '012345');
      await tap(tester, 'Verify and continue');
      expect(find.text('Create your profile'), findsOneWidget);
      store.clearSession();
    },
  );

  testWidgets('a rejected email stays on signup without creating a profile', (
    tester,
  ) async {
    await openSignup(tester, deliveryFails: true);
    await credentials(tester);
    await tap(tester, 'Create account');
    expect(
      find.text(
        'We couldn’t send your confirmation code. Please try again later.',
      ),
      findsOneWidget,
    );
    expect(find.text('Check your email'), findsNothing);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(store.me, isNull);
  });

  for (final returning in [false, true]) {
    testWidgets(
      returning
          ? 'Google returns an existing student to the same profile and wallet'
          : 'Google opens the provider and a successful callback loads setup',
      (tester) async {
        await openSignup(tester, returning: returning);
        Uri? opened;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/url_launcher'),
          (call) async {
            opened = Uri.parse(call.arguments['url']);
            return true;
          },
        );
        await tap(tester, 'Continue with Google');
        expect(opened?.queryParameters['provider'], 'google');
        expect(
          opened?.queryParameters['redirect_to'],
          'app.skillmate.skillmate://login-callback/',
        );
        expect(store.me, isNull);
        await store.client!.auth.getSessionFromUrl(
          Uri.parse(
            '${opened!.queryParameters['redirect_to']}?code=test-google-code',
          ),
        );
        await tester.pumpAndSettle();
        expect(store.me, user['id']);
        if (returning) {
          expect(find.byType(Home), findsOneWidget);
          expect(find.byType(ProfileForm), findsNothing);
          expect(store.state['wallet'], {'available': 0, 'held': 0});
        } else {
          expect(find.text('Create your profile'), findsOneWidget);
        }
        store.clearSession();
      },
    );
  }

  testWidgets('cancelling Google leaves email sign-in available', (
    tester,
  ) async {
    await openSignup(tester, returning: true);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (_) async => true,
    );
    await tap(tester, 'Continue with Google');
    final auth = store.client!.auth;
    try {
      await auth.getSessionFromUrl(
        Uri.parse(
          'app.skillmate.skillmate://login-callback/?error=access_denied&error_description=',
        ),
      );
      fail('A cancelled sign-in cannot create a session.');
    } on AuthException catch (error, trace) {
      // Simulate the deep-link listener forwarding the failure to Gate.
      // ignore: invalid_use_of_internal_member
      auth.notifyException(error, trace);
    }
    await tester.pumpAndSettle();
    expect(store.me, isNull);
    expect(find.text('Continue with Google'), findsOneWidget);
    await tap(tester, 'Already have an account? Sign in');
    await credentials(tester);
    await tap(tester, 'Sign in');
    expect(find.byType(Home), findsOneWidget);
    store.clearSession();
  });

  testWidgets('returning email users go straight home', (tester) async {
    await openSignup(tester, returning: true);
    await tap(tester, 'Already have an account? Sign in');
    await credentials(tester);
    await tap(tester, 'Sign in');
    expect(find.byType(Home), findsOneWidget);
    expect(find.byType(ProfileForm), findsNothing);
    store.clearSession();
  });

  testWidgets(
    'a sign-out event discards a private form before the next login',
    (tester) async {
      await openSignup(tester, returning: true);
      Future<void> signIn() async {
        await tap(tester, 'Already have an account? Sign in');
        await credentials(tester);
        await tap(tester, 'Sign in');
        expect(find.byType(Home), findsOneWidget);
      }

      await signIn();
      await tap(tester, 'Profile');
      await tester.tap(find.byTooltip('Edit profile'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Private draft');
      await store.client!.auth.signOut(scope: SignOutScope.local);
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );
      expect(store.me, isNull);
      expect(find.text('Private draft', skipOffstage: false), findsNothing);
      await signIn();
      expect(find.byType(ProfileForm, skipOffstage: false), findsNothing);
      expect(Navigator.canPop(tester.element(find.byType(Home))), isFalse);
      store.clearSession();
    },
  );
}
