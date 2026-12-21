import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skillmate/main.dart';
import 'package:skillmate/store.dart';

void main() {
  testWidgets('only an existing request retains its removed method', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(520, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(store.clearSession);
    store.state = {
      'me': 'requester',
      'profiles': [
        {'id': 'helper', 'name': 'Elif Kaya'},
      ],
      'wallet': {'available': 90, 'held': 0},
    };
    final offer = <String, dynamic>{
      'owner': 'helper',
      'title': 'Renamed listing',
      'modes': ['free'],
      'minutes': 60,
    };
    final deal = <String, dynamic>{
      'requester': 'requester',
      'helper': 'helper',
      'terms': {
        'title': 'Logo design',
        'mode': 'hours',
        'description': 'Club logo',
        'minutes': 60,
        'deadline': 'Friday',
        'place': 'Online',
      },
    };
    await tester.pumpWidget(MaterialApp(home: Proposal(offer)));
    expect(find.text('Skill Hours'), findsNothing);
    await tester.pumpWidget(
      MaterialApp(
        home: Proposal(offer, existing: deal, key: UniqueKey()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Free help'), findsOneWidget);
    expect(find.text('Skill Hours'), findsOneWidget);
    expect(find.text('Skill Minutes to transfer'), findsOneWidget);
    expect(find.text('Logo design'), findsOneWidget);
    expect(find.text('Renamed listing'), findsNothing);
    await tester.enterText(find.widgetWithText(TextField, 'Friday'), 'Monday');
    await tester.tap(find.text('Next: review the deal'));
    await tester.pumpAndSettle();
    expect(find.text('Monday'), findsOneWidget);
    expect(find.text('Logo design'), findsOneWidget);
    expect(find.text('Skill Hours'), findsOneWidget);
    expect(find.text('Send revised terms'), findsOneWidget);
  });
}
