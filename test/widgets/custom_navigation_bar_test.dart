import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:royal_airlines/shared/widgets/custom_navigation_bar.dart';

void main() {
  testWidgets(
    'CustomNavigationBar deja libre el área de navegación del sistema',
    (tester) async {
      // Simula un móvil con navegación por botones (inset inferior alto) y
      // cutouts laterales en horizontal.
      // FakeViewPadding se expresa en píxeles físicos; DPR 1 hace que los
      // valores coincidan 1:1 con los píxeles lógicos.
      tester.view.devicePixelRatio = 1.0;
      tester.view.padding = const FakeViewPadding(
        left: 8,
        right: 8,
        bottom: 48,
      );
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: CustomNavigationBar(
              currentIndex: 0,
              onTap: (_) {},
              items: const [
                NavItem(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: 'Inicio',
                ),
              ],
            ),
          ),
        ),
      );

      final padding = tester.widget<Padding>(
        find
            .descendant(
              of: find.byType(CustomNavigationBar),
              matching: find.byType(Padding),
            )
            .first,
      );

      expect(
        padding.padding,
        const EdgeInsets.fromLTRB(14 + 8, 0, 14 + 8, 16 + 48),
      );
    },
  );
}
