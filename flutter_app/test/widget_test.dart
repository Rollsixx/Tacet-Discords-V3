import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tacet_discords_dev/app.dart';
import 'package:tacet_discords_dev/core/build_environment.dart';
import 'package:tacet_discords_dev/design/components.dart';
import 'package:tacet_discords_dev/design/tacet_theme.dart';

void setViewport(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('Android launch branding is visible then releases the application', (tester) async {
    setViewport(tester, const Size(390, 844));
    await tester.pumpWidget(const TacetDiscordsApp(initialLocation: '/', showStartupBranding: true));
    expect(find.byKey(const ValueKey('startup-branding')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byKey(const ValueKey('startup-branding')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('startup-branding')), findsNothing);
    expect(find.byKey(const ValueKey('home-search')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test('unconfigured Android remains disconnected', () {
    expect(BuildEnvironment.resolve(web: false, page: Uri(), configured: ''), isNull);
  });
  test('legacy teal and charcoal tokens are retained', () {
    expect(TacetTokens.accent.toARGB32(), 0xff76e4df);
    expect(TacetTokens.background.toARGB32(), 0xff090b0f);
  });
  for (final size in [const Size(320, 640), const Size(390, 844), const Size(600, 900), const Size(768, 1024), const Size(1024, 768), const Size(1440, 900)]) {
    testWidgets('responsive shell at ${size.width} logical pixels', (tester) async {
      setViewport(tester, size);
      await tester.pumpWidget(const TacetDiscordsApp(initialLocation: '/'));
      await tester.pumpAndSettle();
      expect(find.text('Backend disconnected'), findsOneWidget);
      final brand = find.byKey(const ValueKey('brand-home'));
      expect(brand, findsOneWidget);
      expect(tester.getRect(brand).left, greaterThanOrEqualTo(0));
      expect(tester.getRect(brand).right, lessThanOrEqualTo(size.width));
      expect(find.text('V3 / BETA'), size.width > 900 ? findsOneWidget : findsNothing);
      expect(find.byKey(const ValueKey('home-search')), findsOneWidget);
      expect(find.byKey(const ValueKey('nav-/leaderboards')), findsOneWidget);
      expect(find.byKey(const ValueKey('mobile-navigation')), size.width < 600 ? findsOneWidget : findsNothing);
      expect(find.byKey(const ValueKey('header-navigation')), size.width >= 600 ? findsOneWidget : findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('nav-/leaderboards')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('leaderboard-search')), findsOneWidget);
      expect(find.text('Rankings not connected'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('nav-/')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home-search')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('deep link preserves query context', (tester) async {
    setViewport(tester, const Size(390, 844));
    await tester.pumpWidget(const TacetDiscordsApp(initialLocation: '/profiles?search=Test%20Rover'));
    await tester.pumpAndSettle();
    expect(find.text('Search context: Test Rover'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('search routes to profiles without inventing results', (tester) async {
    setViewport(tester, const Size(1440, 900));
    await tester.pumpWidget(const TacetDiscordsApp(initialLocation: '/'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('home-search')), '812345678');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Search context: 812345678'), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-search')), findsOneWidget);
  });
  testWidgets('overlay excludes normal navigation', (tester) async {
    setViewport(tester, const Size(1440, 900));
    await tester.pumpWidget(const TacetDiscordsApp(initialLocation: '/hall-of-fame/overlay'));
    await tester.pumpAndSettle();
    expect(find.text('Tournament overlay'), findsOneWidget);
    expect(find.byKey(const ValueKey('header-navigation')), findsNothing);
    expect(find.byKey(const ValueKey('mobile-navigation')), findsNothing);
  });
  testWidgets('unknown route has recoverable navigation', (tester) async {
    await tester.pumpWidget(const TacetDiscordsApp(initialLocation: '/unknown'));
    await tester.pumpAndSettle();
    expect(find.text('Page not found'), findsOneWidget);
    await tester.tap(find.text('Back to Home'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-search')), findsOneWidget);
  });
  testWidgets('shared error state retry is functional', (tester) async {
    var retried = false;
    await tester.pumpWidget(MaterialApp(theme: TacetTheme.dark(), home: Scaffold(body: TacetState(
      kind: TacetStateKind.error, title: 'Unable to load', message: 'Try again later.', onRetry: () { retried = true; },
    ))));
    await tester.tap(find.text('Try again'));
    expect(retried, isTrue);
  });
}
