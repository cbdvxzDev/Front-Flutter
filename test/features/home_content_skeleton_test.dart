import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:royal_airlines/features/home/widgets/home_content_skeleton.dart';
import 'package:royal_airlines/shared/widgets/skeleton.dart';

/// El skeleton de Home debe ocupar la silueta completa (buscador,
/// promociones y destinos) y sobrevivir a una pantalla pequeña sin
/// desbordarse, porque es lo único visible mientras la API responde.
void main() {
  testWidgets(
    'HomeContentSkeleton muestra las secciones y no desborda en pantalla pequeña',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(20),
              child: HomeContentSkeleton(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.byType(HomeContentSkeleton), findsOneWidget);
      expect(find.byType(SkeletonBox), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
