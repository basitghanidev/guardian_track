import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_track/core/theme/app_theme.dart';
import 'package:guardian_track/models/app_role.dart';
import 'package:guardian_track/screens/role_selection_screen.dart';

void main() {
  testWidgets('RoleSelectionScreen shows both modes and triggers callbacks', (
    WidgetTester tester,
  ) async {
    AppRole? selected;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: RoleSelectionScreen(
          onRoleSelected: (role) => selected = role,
        ),
      ),
    );

    expect(find.text('GuardianTrack'), findsOneWidget);
    expect(find.text('Parent / Viewer Mode'), findsOneWidget);
    expect(find.text('Child / Tracker Mode'), findsOneWidget);

    await tester.ensureVisible(find.text('Parent / Viewer Mode'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Parent / Viewer Mode'));
    await tester.pump();
    expect(selected, AppRole.parent);

    await tester.ensureVisible(find.text('Child / Tracker Mode'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Child / Tracker Mode'));
    await tester.pump();
    expect(selected, AppRole.child);
  });
}
