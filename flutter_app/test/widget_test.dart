import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tacet_discords_dev/app.dart';
import 'package:tacet_discords_dev/core/build_environment.dart';

void main() {
  test('unconfigured Android remains disconnected', () {
    expect(BuildEnvironment.resolve(web: false, page: Uri(), configured: ''), isNull);
  });
  for (final size in [const Size(390, 844), const Size(1440, 900)]) {
    testWidgets('startup at ${size.width} logical pixels', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const TacetDiscordsApp());
      expect(find.text('Flutter foundation'), findsOneWidget);
      expect(find.text('Backend disconnected'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
