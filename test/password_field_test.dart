import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glimpse/screens/auth/auth_widgets.dart';

void main() {
  testWidgets('password is hidden by default and only visible while toggled', (tester) async {
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: PasswordField(controller: ctrl))));

    TextField field() => tester.widget<TextField>(find.byType(TextField));

    // Hidden before the user types anything.
    expect(field().obscureText, isTrue);

    await tester.enterText(find.byType(TextField), 'secret123');
    await tester.pump();
    // Still hidden while typing.
    expect(field().obscureText, isTrue);

    // The eye button reveals it...
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();
    expect(field().obscureText, isFalse);

    // ...and hides it again.
    await tester.tap(find.byIcon(Icons.visibility_off_outlined));
    await tester.pump();
    expect(field().obscureText, isTrue);
  });

  testWidgets('two password fields toggle independently', (tester) async {
    final a = TextEditingController();
    final b = TextEditingController();
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          PasswordField(controller: a),
          PasswordField(controller: b, label: 'Confirm password'),
        ]),
      ),
    ));

    List<TextField> fields() => tester.widgetList<TextField>(find.byType(TextField)).toList();
    expect(fields().every((f) => f.obscureText), isTrue);

    await tester.tap(find.byIcon(Icons.visibility_outlined).first);
    await tester.pump();
    expect(fields()[0].obscureText, isFalse);
    expect(fields()[1].obscureText, isTrue, reason: 'the confirm field must stay hidden');
  });
}
