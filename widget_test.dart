import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rootx_app/core/rootx_settings.dart';
import 'package:rootx_app/rootx_app.dart';

void main() {
  testWidgets('ROOTX shell renders the dashboard and navigation', (tester) async {
    void record(String message, String kind) {}

    await tester.pumpWidget(
      MaterialApp(
        home: RootxShell(
          settings: RootxSettings.defaults,
          activity: const [],
          onSettingsChanged: (_) {},
          onActivity: record,
          onReset: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ROOTX'), findsWidgets);
    expect(find.text('خانه'), findsOneWidget);
    expect(find.text('نمای کلی دستگاه'), findsOneWidget);
    expect(find.byIcon(Icons.devices_rounded), findsWidgets);
  });

  testWidgets('mobile navigation can open settings', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    void record(String message, String kind) {}

    await tester.pumpWidget(
      MaterialApp(
        home: RootxShell(
          settings: RootxSettings.defaults,
          activity: const [],
          onSettingsChanged: (_) {},
          onActivity: record,
          onReset: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('تنظیمات'));
    await tester.pumpAndSettle();
    expect(find.text('شخصی‌سازی ROOTX'), findsOneWidget);
  });
}
