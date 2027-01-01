import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:child_safety_monitor/screens/child_profile/child_profile_screen.dart';
import 'package:child_safety_monitor/providers/app_state.dart';
import 'package:child_safety_monitor/data/models/app_models.dart';

class _FakeChildrenNotifier extends ChildrenNotifier {
  _FakeChildrenNotifier(List<ChildModel> initial) {
    state = initial;
  }
}

class _FakeAlertsNotifier extends AlertsNotifier {
  _FakeAlertsNotifier(List<AlertModel> initial) {
    state = initial;
  }
}

void main() {
  for (final width in [1200.0, 1400.0]) {
    testWidgets(
      'ChildProfileScreen renders screen time with isolated data at width $width',
      (tester) => _checkScreenTime(tester, width),
    );
  }
}

Future<void> _checkScreenTime(WidgetTester tester, double width) async {
  final testChild = ChildModel(
    id: 'test_child',
    name: 'Test Child',
    riskLevel: 25,
    lastActive: DateTime(2026, 1, 1),
    deviceName: 'Pixel 7',
  );

  tester.view.physicalSize = Size(width, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        childrenProvider.overrideWith((ref) => _FakeChildrenNotifier([testChild])),
        alertsProvider.overrideWith((ref) => _FakeAlertsNotifier([])),
      ],
      child: const MaterialApp(
        home: ChildProfileScreen(childId: 'test_child'),
      ),
    ),
  );

  expect(find.text('Test Child'), findsOneWidget);

  // Verify Screen Time Today title
  expect(find.text('Screen Time Today'), findsOneWidget);

  // Total hours calculated: 2.5 + 1.8 + 1.2 + 0.8 + 0.5 = 6.8h total
  expect(find.text('6.8h total'), findsOneWidget);

  // Verify categories render
  expect(find.text('Education'), findsOneWidget);
  expect(find.text('Social Media'), findsOneWidget);
  expect(find.text('Gaming'), findsOneWidget);
  expect(find.text('Entertainment'), findsOneWidget);
  expect(find.text('Other'), findsOneWidget);

  // Verify category hours text
  expect(find.text('2.5h'), findsOneWidget);
  expect(find.text('1.8h'), findsOneWidget);
  expect(find.text('1.2h'), findsOneWidget);
  expect(find.text('0.8h'), findsOneWidget);
  expect(find.text('0.5h'), findsOneWidget);

  // The risk gauge can also render a pie chart.
  final screenTimeCharts = tester
      .widgetList<PieChart>(find.byType(PieChart))
      .where((chart) => chart.data.sections.length == 5);
  expect(screenTimeCharts, hasLength(1));
  expect(
    screenTimeCharts.single.data.sections.map((section) => section.value),
    orderedEquals([2.5, 1.8, 1.2, 0.8, 0.5]),
  );
}
