// The shared form field: digits only, show/hide password, keyboard action.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/field.dart';
import 'package:ptglobal_app/core/theme.dart';

Widget _host(Widget child) => MaterialApp(
  theme: buildPtgTheme(),
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

void main() {
  testWidgets('digits keeps 0-9 and cuts at the length', (t) async {
    final c = TextEditingController();
    await t.pumpWidget(_host(PtgField(label: 'PIN', controller: c, digits: 6)));
    await t.enterText(find.byType(TextField), '12a3-4567 89');
    expect(c.text, '123456');
  });

  testWidgets('password can be shown and hidden', (t) async {
    final c = TextEditingController(text: 'secret');
    await t.pumpWidget(
      _host(PtgField(label: 'Password', controller: c, obscure: true)),
    );
    TextField field() => t.widget<TextField>(find.byType(TextField));
    expect(field().obscureText, isTrue);
    await t.tap(find.byTooltip('Show password'));
    await t.pump();
    expect(field().obscureText, isFalse);
    expect(find.byTooltip('Hide password'), findsOneWidget);
  });

  testWidgets('keyboard says next by default, done when told, and submits', (
    t,
  ) async {
    String? submitted;
    final c = TextEditingController();
    await t.pumpWidget(
      _host(
        Column(
          children: [
            PtgField(label: 'A', controller: TextEditingController()),
            PtgField(
              label: 'B',
              controller: c,
              action: TextInputAction.done,
              onSubmitted: (v) => submitted = v,
            ),
          ],
        ),
      ),
    );
    final fields = t.widgetList<TextField>(find.byType(TextField)).toList();
    expect(fields[0].textInputAction, TextInputAction.next);
    expect(fields[1].textInputAction, TextInputAction.done);
    await t.enterText(find.byType(TextField).last, 'x');
    await t.testTextInput.receiveAction(TextInputAction.done);
    expect(submitted, 'x');
  });

  testWidgets('error text shows under the box', (t) async {
    await t.pumpWidget(
      _host(
        PtgField(
          label: 'Email',
          controller: TextEditingController(),
          errorText: 'Enter a valid email',
        ),
      ),
    );
    expect(find.text('Enter a valid email'), findsOneWidget);
  });
}
