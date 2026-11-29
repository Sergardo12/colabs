import 'package:colabs_frontend/core/constants/app_strings.dart';
import 'package:colabs_frontend/features/home/pages/widgets/bottom_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget buildBar({
  required int currentIndex,
  required bool isColaborador,
  required ValueChanged<int> onTap,
}) {
  return MaterialApp(
    home: Scaffold(
      body: const SizedBox.shrink(),
      bottomNavigationBar: ColabsBottomNav(
        currentIndex: currentIndex,
        isColaborador: isColaborador,
        onTap: onTap,
      ),
    ),
  );
}

void main() {
  testWidgets('cada item llama onTap con su indice', (tester) async {
    final tapped = <int>[];

    await tester.pumpWidget(
      buildBar(
        currentIndex: -1,
        isColaborador: false,
        onTap: tapped.add,
      ),
    );

    final icons = <IconData>[
      Icons.home_outlined,
      Icons.group_outlined,
      Icons.search,
      Icons.checklist_outlined,
      Icons.favorite_outline,
    ];

    for (final icon in icons) {
      await tester.tap(find.byIcon(icon));
      await tester.pump();
    }

    expect(tapped, <int>[0, 1, 2, 3, 4]);
  });

  testWidgets('isColaborador alterna Favoritos y Solicitudes', (tester) async {
    await tester.pumpWidget(
      buildBar(
        currentIndex: -1,
        isColaborador: false,
        onTap: (_) {},
      ),
    );

    expect(find.bySemanticsLabel(AppStrings.navFavorites), findsOneWidget);
    expect(
      find.bySemanticsLabel(AppStrings.navSpecialtyRequests),
      findsNothing,
    );

    final tapped = <int>[];

    await tester.pumpWidget(
      buildBar(
        currentIndex: -1,
        isColaborador: true,
        onTap: tapped.add,
      ),
    );

    expect(find.bySemanticsLabel(AppStrings.navFavorites), findsNothing);
    expect(
      find.bySemanticsLabel(AppStrings.navSpecialtyRequests),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.assignment_outlined));
    await tester.pump();

    expect(tapped, <int>[4]);
  });
}
