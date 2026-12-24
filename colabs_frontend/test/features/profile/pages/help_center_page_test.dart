import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colabs_frontend/features/profile/pages/help_center_page.dart';

void main() {
  Widget wrap(ThemeData theme) =>
      MaterialApp(theme: theme, home: const HelpCenterPage());

  testWidgets('HelpCenterPage caso 2 tema claro', (tester) async {
    await tester.pumpWidget(wrap(ThemeData.light()));
    expect(find.text('Reportar a un colaborador'), findsOneWidget);
    expect(find.text('Servicio'), findsOneWidget);
    final icon = tester.widget<Icon>(find.byIcon(Icons.flag_outlined));
    expect(icon.color, const Color(0xFFFF6200));
  });

  testWidgets('HelpCenterPage caso 2 tema oscuro', (tester) async {
    await tester.pumpWidget(wrap(ThemeData.dark()));
    expect(find.text('Reportar a un colaborador'), findsOneWidget);
    final icon = tester.widget<Icon>(find.byIcon(Icons.flag_outlined));
    expect(icon.color, const Color(0xFFFF6200));
  });
}
