import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit_alarm/main.dart';
import 'package:orbit_alarm/orbit_native.dart';
import 'package:orbit_alarm/pages.dart';
import 'package:orbit_alarm/toys.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
}

void main() {
  testWidgets('home shows clock, toys, and the example alarm', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const OrbitApp());
    await _settle(tester);

    expect(find.text('ORBIT'), findsOneWidget);
    expect(find.text('Alarm kamu'), findsOneWidget);
    expect(find.text('Alarm baru'), findsOneWidget);
    expect(find.byType(SvgPicture), findsWidgets);

    // Dragging the main planet straight upward must drag the toy, not scroll away.
    await tester.drag(
      find.bySemanticsLabel(
        'Planet alarm koral. Seret untuk bermain, ketuk untuk memantulkan.',
      ),
      const Offset(0, -90),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('ORBIT'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('theme toggle switches to black mode', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const OrbitApp());
    await _settle(tester);

    await tester.tap(find.byIcon(Icons.nightlight_round));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, isNull);
    expect(find.byIcon(Icons.wb_sunny_outlined), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sidebar opens from ORBIT wordmark and navigates all pages', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const OrbitApp());
    await _settle(tester);

    // Open drawer by tapping ORBIT text.
    await tester.tap(find.text('ORBIT'));
    await _settle(tester);
    expect(find.text('Stopwatch'), findsOneWidget);
    expect(find.text('Timer'), findsOneWidget);
    expect(find.text('Pengaturan'), findsOneWidget);

    // Navigate to Stopwatch, start, lap, reset.
    await tester.tap(find.text('Stopwatch'));
    await _settle(tester);
    expect(find.text('Mulai'), findsOneWidget);
    await tester.tap(find.text('Mulai'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Jeda'), findsOneWidget);
    await tester.tap(find.text('Flag'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Flag 1'), findsOneWidget);
    await tester.tap(find.text('Ulang'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Belum ada Flag'), findsOneWidget);

    // Navigate to Timer, test presets & interactive decor.
    await tester.tap(find.text('ORBIT'));
    await _settle(tester);
    await tester.tap(find.text('Timer'));
    await _settle(tester);
    expect(find.text('05:00'), findsOneWidget);
    await tester.tap(find.text('1m'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('01:00'), findsOneWidget);
    expect(find.byType(OrbitToy), findsAtLeastNWidgets(6));

    // Navigate to Settings, switch to English, open About, verify burger drawer.
    await tester.tap(find.text('ORBIT'));
    await _settle(tester);
    await tester.tap(find.text('Pengaturan'));
    await _settle(tester);
    await tester.tap(find.text('English'));
    await _settle(tester);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Drag and Shake'), findsOneWidget);

    // Trigger shake signal safely.
    OrbitNative.triggerShake();
    await tester.pump(const Duration(milliseconds: 150));

    // Open About page and check its burger drawer works + GitHub copy.
    await tester.ensureVisible(find.text('About').last);
    await tester.tap(find.text('About').last);
    await _settle(tester);
    expect(find.text('github.com/nanditosetyawan'), findsOneWidget);
    await tester.tap(find.text('github.com/nanditosetyawan'));
    await _settle(tester);
    expect(find.text('Copied: github.com/nanditosetyawan'), findsOneWidget);
    await tester.tap(
      find
          .descendant(
            of: find.byType(OrbitHeader),
            matching: find.text('ORBIT'),
          )
          .last,
    );
    await _settle(tester);
    await tester.tap(find.text('Alarm'));
    await _settle(tester);
    expect(find.text('Your alarms'), findsOneWidget);
    expect(find.text('New alarm'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('alarm editor opens sound picker with file option', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const OrbitApp());
    await _settle(tester);

    await tester.tap(find.text('Alarm baru'));
    await _settle(tester);
    expect(find.text('Suara alarm'), findsOneWidget);

    // Name input must be capped at 20 characters including spaces.
    await tester.enterText(
      find.byType(TextField),
      '12345678901234567890EXTRA',
    );
    final tf = tester.widget<TextField>(find.byType(TextField));
    expect(tf.controller?.text, '12345678901234567890');

    await tester.ensureVisible(find.text('Suara alarm'));
    await tester.tap(find.text('Suara alarm'));
    await _settle(tester);
    expect(find.text('Planet'), findsOneWidget);
    expect(find.text('Pilih file suara...'), findsOneWidget);

    await tester.tap(find.text('Planet'));
    await _settle(tester);
    expect(find.text('Planet'), findsOneWidget);

    await tester.ensureVisible(find.text('Simpan alarm'));
    await tester.tap(find.text('Simpan alarm'));
    await _settle(tester);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reduced motion builds cleanly without errors', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: OrbitApp(),
      ),
    );
    await _settle(tester);
    expect(find.text('ORBIT'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
