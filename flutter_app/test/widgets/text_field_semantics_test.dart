import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:road_watch/core/theme/app_theme.dart';
import 'package:road_watch/features/auth/otp_input.dart';
import 'package:road_watch/shared/widgets/ui.dart';

/// Regression test (audit 2026-12-04): every AppTextField must be ONE editable text-field node that
/// carries the visible label. Previously a wrapping `Semantics(textField: true)` produced a second,
/// non-editable "text field" with the label (a disabled <input> on the web) and left the real,
/// editable field unnamed — screen readers announced an unlabelled password box.
void main() {
  List<SemanticsNode> textFields(WidgetTester tester) =>
      find.semantics.byPredicate((node) => node.getSemanticsData().flagsCollection.isTextField).evaluate().toList();

  Future<void> pump(WidgetTester tester, Widget field) => tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(16), child: field),
      ),
    ),
  );

  testWidgets('a password field is one labelled, editable node and the reveal button stays separate', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, AppTextField(label: 'Password', controller: TextEditingController(), obscure: true));

    final fields = textFields(tester);
    expect(fields, hasLength(1), reason: 'exactly one text-field node per AppTextField');
    final data = fields.single.getSemanticsData();
    expect(data.label, contains('Password'));
    expect(data.flagsCollection.isObscured, isTrue);
    expect(data.flagsCollection.isEnabled, Tristate.isTrue);
    // The reveal button is still its own, tappable button (not merged into the field).
    final reveal = tester.getSemantics(find.byTooltip('Show password')).getSemanticsData();
    expect(reveal.flagsCollection.isButton, isTrue);
    expect(reveal.flagsCollection.isTextField, isFalse);
    expect(reveal.tooltip, 'Show password');
    expect(reveal.hasAction(SemanticsAction.tap), isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(textFields(tester).single.getSemanticsData().flagsCollection.isObscured, isFalse, reason: 'tapping reveals the password');
    expect(find.byTooltip('Hide password'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a field with a hint keeps its label as the accessible name', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, AppTextField(label: 'Mobile number', controller: TextEditingController(), placeholder: '+92 300 1234567'));
    final fields = textFields(tester);
    expect(fields, hasLength(1));
    expect(fields.single.getSemanticsData().label, contains('Mobile number'));
    handle.dispose();
  });

  testWidgets('an optional field announces "(optional)"', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, AppTextField(label: 'Description', controller: TextEditingController(), optional: true));
    expect(textFields(tester).single.getSemanticsData().label, contains('Description (optional)'));
    handle.dispose();
  });

  testWidgets('the OTP input is one labelled, enabled, focusable text field that accepts digits', (tester) async {
    final handle = tester.ensureSemantics();
    var value = '';
    var completed = false;
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => OtpInput(value: value, onChanged: (v) => setState(() => value = v), onCompleted: () => completed = true),
      ),
    );
    final fields = textFields(tester);
    expect(fields, hasLength(1), reason: 'the drawn boxes must not add nodes and the real field must not be hidden');
    final data = fields.single.getSemanticsData();
    expect(data.label, contains('Verification code, 6 digits'));
    expect(data.flagsCollection.isEnabled, Tristate.isTrue);
    expect(data.hasAction(SemanticsAction.tap) || data.hasAction(SemanticsAction.focus), isTrue, reason: 'assistive technology can activate it');

    await tester.enterText(find.byType(TextField), '12a3456');
    await tester.pump();
    expect(value, '123456', reason: 'digits only, at most six');
    expect(completed, isTrue);
    expect(textFields(tester).single.getSemanticsData().value, '123456');
    handle.dispose();
  });
}
