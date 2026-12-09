import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_analytics_kit/smart_analytics_kit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  group('EventLogList', () {
    testWidgets('renders logged events newest first', (tester) async {
      final client = AnalyticsClient();
      client.log('app_open');
      client.log('screen_view', <String, Object?>{'screen': 'home'});

      await tester.pumpWidget(host(EventLogList(client: client)));

      expect(find.text('app_open'), findsOneWidget);
      expect(find.text('screen_view'), findsOneWidget);
      expect(find.textContaining('screen: home'), findsOneWidget);
      expect(find.byType(ListTile), findsNWidgets(2));
    });

    testWidgets('shows the empty label when nothing is recorded', (tester) async {
      final client = AnalyticsClient();

      await tester.pumpWidget(host(EventLogList(client: AnalyticsClient())));

      expect(find.byType(ListTile), findsNothing);
      expect(find.text('No events recorded yet'), findsOneWidget);
      expect(client.recent, isEmpty);
    });

    testWidgets('follows the ambient theme — colours come from ColorScheme',
        (tester) async {
      final client = AnalyticsClient()..log('themed');
      final seed = const Color(0xFF123456);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorSchemeSeed: seed, useMaterial3: true),
          home: Scaffold(body: EventLogList(client: client)),
        ),
      );

      final context = tester.element(find.byType(EventLogList));
      final icon = tester.widget<Icon>(find.byIcon(Icons.bolt_rounded));
      expect(icon.color, Theme.of(context).colorScheme.primary);
    });

    testWidgets('maxRows caps the rendered rows', (tester) async {
      final client = AnalyticsClient();
      for (var i = 0; i < 10; i++) {
        client.log('e$i');
      }

      await tester.pumpWidget(host(EventLogList(client: client, maxRows: 3)));

      expect(find.byType(ListTile), findsNWidgets(3));
      expect(find.text('e9'), findsOneWidget);
      expect(find.text('e0'), findsNothing);
    });
  });
}
