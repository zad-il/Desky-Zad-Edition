import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:desky/core/localization/app_translation.dart';
import 'package:desky/core/utils/color_utils.dart';
import 'package:desky/data/models/subject_model.dart';
import 'package:desky/features/timer/widgets/subject_management_dialog.dart';

const _math = SubjectModel(
  id: 1,
  title: 'Matemática',
  colorInt: 4292557552,
  studyMs: 3600000,
);

const _history = SubjectModel(
  id: 2,
  title: 'História',
  colorInt: 4283215696,
  studyMs: 7200000,
);

Future<void> _pumpDialog(
  WidgetTester tester, {
  required List<SubjectModel> subjects,
  required ValueChanged<SubjectModel> onSelectSubject,
  required Future<SubjectModel?> Function(String title, int colorInt) onCreateSubject,
  Function(SubjectModel subject)? onUpdateSubject,
  int? activeSubjectId,
  int activeElapsedMs = 0,
  Size physicalSize = const Size(1000, 700),
}) async {
  tester.view.physicalSize = physicalSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appTranslationProvider.overrideWith(
          (ref) => AppTranslationNotifier(ref)..state = const AppTranslation(languageCode: 'en'),
        ),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: SubjectManagementDialog(
            subjects: subjects,
            selectedSubject: null,
            activeSubjectId: activeSubjectId,
            activeElapsedMs: activeElapsedMs,
            onSelectSubject: onSelectSubject,
            onCreateSubject: onCreateSubject,
            onUpdateSubject: onUpdateSubject ?? (_) {},
            onArchiveSubject: (_, __) {},
            onDeleteSubject: (_) {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('SubjectManagementDialog lists subjects and selects one', (tester) async {
    SubjectModel? selected;
    await _pumpDialog(
      tester,
      subjects: const [_math, _history],
      onSelectSubject: (sub) => selected = sub,
      onCreateSubject: (_, __) async => null,
    );

    expect(find.text('Matemática'), findsOneWidget);
    expect(find.text('História'), findsOneWidget);

    await tester.tap(find.text('História'));
    await tester.pumpAndSettle();

    expect(selected, isNotNull);
    expect(selected!.id, equals(2));
    expect(selected!.title, equals('História'));
  });

  testWidgets('tapping the empty area of a row selects the subject', (tester) async {
    SubjectModel? selected;
    await _pumpDialog(
      tester,
      subjects: const [_math, _history],
      onSelectSubject: (sub) => selected = sub,
      onCreateSubject: (_, __) async => null,
    );

    // Taps outside the label, on the row's empty space: that was the dead zone of
    // the previous GestureDetector, which only responded where the Text painted.
    final titleRect = tester.getRect(find.text('História'));
    await tester.tapAt(Offset(titleRect.right + 60, titleRect.center.dy));
    await tester.pumpAndSettle();

    expect(selected, isNotNull);
    expect(selected!.id, equals(2));
  });

  testWidgets('a subject created from the dialog appears without reopening it', (tester) async {
    await _pumpDialog(
      tester,
      subjects: const [_math],
      onSelectSubject: (_) {},
      onCreateSubject: (title, colorInt) async =>
          SubjectModel(id: 3, title: title, colorInt: colorInt),
    );

    await tester.tap(find.widgetWithText(OutlinedButton, 'New Subject'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Química');
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();

    expect(find.text('Química'), findsOneWidget);
    expect(find.text('Matemática'), findsOneWidget);
  });

  testWidgets('a duplicate subject title is rejected and not created', (tester) async {
    var createCalls = 0;
    await _pumpDialog(
      tester,
      subjects: const [_math],
      onSelectSubject: (_) {},
      onCreateSubject: (_, __) async {
        createCalls++;
        return null;
      },
    );

    await tester.tap(find.widgetWithText(OutlinedButton, 'New Subject'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '  matemática  ');
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();

    expect(createCalls, equals(0));
    expect(find.byType(AlertDialog), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration?.errorText, isNotNull);
  });

  testWidgets('an empty subject title is rejected and not created', (tester) async {
    var createCalls = 0;
    await _pumpDialog(
      tester,
      subjects: const [_math],
      onSelectSubject: (_) {},
      onCreateSubject: (_, __) async {
        createCalls++;
        return null;
      },
    );

    await tester.tap(find.widgetWithText(OutlinedButton, 'New Subject'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();

    expect(createCalls, equals(0));
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('subjects are sorted by today study time descending with live elapsed and stable ties', (tester) async {
    const zeroFirst = SubjectModel(id: 10, title: 'Zero A', colorInt: 0xFFD9383A, studyMs: 0, order: 1);
    const zeroSecond = SubjectModel(id: 11, title: 'Zero B', colorInt: 0xFF2F64D4, studyMs: 0, order: 2);
    const tiedLow = SubjectModel(id: 12, title: 'Four A', colorInt: 0xFF2EA043, studyMs: 240000, order: 5);
    const tiedLowTwo = SubjectModel(id: 13, title: 'Four B', colorInt: 0xFFF0A202, studyMs: 240000, order: 10);
    const activeSubject = SubjectModel(id: 14, title: 'Active Boost', colorInt: 0xFF7C4DFF, studyMs: 60000, order: 20);
    const highSubject = SubjectModel(id: 15, title: 'High Static', colorInt: 0xFF00897B, studyMs: 3600000, order: 30);

    // Pure sort check covers ties on both `studyMs` and `order`.
    final sorted = SubjectManagementDialog.sortByStudyTime(
      const [zeroFirst, tiedLowTwo, zeroSecond, activeSubject, tiedLow, highSubject],
      activeSubjectId: activeSubject.id,
      activeElapsedMs: 7200000, // 2h unsynced -> 2h 1m total > High Static (1h)
    );
    expect(
      sorted.map((s) => s.title).toList(),
      equals(['Active Boost', 'High Static', 'Four A', 'Four B', 'Zero A', 'Zero B']),
    );

    const sameOrderFirst = SubjectModel(id: 21, title: 'Same 1', colorInt: 0xFFD9383A, studyMs: 0, order: 100);
    const sameOrderSecond = SubjectModel(id: 22, title: 'Same 2', colorInt: 0xFF2F64D4, studyMs: 0, order: 100);
    final stableTie = SubjectManagementDialog.sortByStudyTime(
      const [sameOrderFirst, sameOrderSecond],
    );
    expect(stableTie.map((s) => s.title).toList(), equals(['Same 1', 'Same 2']));

    // Widget render check uses 4 subjects so every row fits inside the 320px viewport.
    await _pumpDialog(
      tester,
      subjects: const [zeroFirst, tiedLow, activeSubject, highSubject],
      activeSubjectId: activeSubject.id,
      activeElapsedMs: 7200000,
      onSelectSubject: (_) {},
      onCreateSubject: (_, __) async => null,
    );

    final yActive = tester.getTopLeft(find.text('Active Boost')).dy;
    final yHigh = tester.getTopLeft(find.text('High Static')).dy;
    final yFourA = tester.getTopLeft(find.text('Four A')).dy;
    final yZeroA = tester.getTopLeft(find.text('Zero A')).dy;

    expect(yActive, lessThan(yHigh));
    expect(yHigh, lessThan(yFourA));
    expect(yFourA, lessThan(yZeroA));
    expect(find.text('2h 1m'), findsOneWidget);
  });

  testWidgets('high-distinction 24-color palette is unique, legible, perceptually separated, and fits at 440x460', (tester) async {
    final colors = ColorUtils.defaultSubjectColors;
    expect(colors.length, equals(24));
    expect(colors.toSet().length, equals(colors.length));

    double srgbToLin(int c) {
      final v = c / 255.0;
      return v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    }

    (double, double, double) toLab(int argb) {
      final r = srgbToLin((argb >> 16) & 0xFF);
      final g = srgbToLin((argb >> 8) & 0xFF);
      final b = srgbToLin(argb & 0xFF);
      final x = (r * 0.4124564 + g * 0.3575761 + b * 0.1804375) / 0.95047;
      final y = (r * 0.2126729 + g * 0.7151522 + b * 0.0721750) / 1.00000;
      final z = (r * 0.0193339 + g * 0.1191920 + b * 0.9503041) / 1.08883;
      const delta = 6.0 / 29.0;
      final threshold = delta * delta * delta;
      double f(double t) => t > threshold
          ? math.pow(t, 1.0 / 3.0).toDouble()
          : t / (3.0 * delta * delta) + 4.0 / 29.0;
      final fx = f(x), fy = f(y), fz = f(z);
      return (116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz));
    }

    for (final c in colors) {
      expect((c >> 24) & 0xFF, equals(0xFF));
      final lum = ColorUtils.fromArgbInt(c).computeLuminance();
      expect(lum, greaterThanOrEqualTo(0.06));
      expect(lum, lessThanOrEqualTo(0.78));
    }

    final labs = colors.map(toLab).toList();
    double minDeltaE76 = double.infinity;
    for (var i = 0; i < labs.length; i++) {
      for (var j = i + 1; j < labs.length; j++) {
        final dl = labs[i].$1 - labs[j].$1;
        final da = labs[i].$2 - labs[j].$2;
        final db = labs[i].$3 - labs[j].$3;
        final dE = math.sqrt(dl * dl + da * da + db * db);
        if (dE < minDeltaE76) minDeltaE76 = dE;
      }
    }
    expect(minDeltaE76, greaterThanOrEqualTo(20.0));

    SubjectModel? updatedSubject;
    const customMobileSubject = SubjectModel(
      id: 99,
      title: 'Mobile Color',
      colorInt: 0xFF425563, // Custom color not in preset palette
      studyMs: 120000,
    );

    await _pumpDialog(
      tester,
      subjects: const [customMobileSubject],
      physicalSize: const Size(440, 460),
      onSelectSubject: (_) {},
      onCreateSubject: (_, __) async => null,
      onUpdateSubject: (s) => updatedSubject = s,
    );
    expect(tester.takeException(), isNull);

    // Add Subject dialog renders 24-color palette without overflow at 440x460.
    await tester.tap(find.widgetWithText(OutlinedButton, 'New Subject'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    // Edit Subject preserves custom mobile color when saving without picking a new one.
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
    await tester.pumpAndSettle();
    expect(updatedSubject, isNotNull);
    expect(updatedSubject!.colorInt, equals(0xFF425563));
  });

  testWidgets('edit subject dialog rejects empty and duplicate names', (tester) async {
    var updateCalls = 0;
    await _pumpDialog(
      tester,
      subjects: const [_math, _history],
      onSelectSubject: (_) {},
      onCreateSubject: (_, __) async => null,
      onUpdateSubject: (_) => updateCalls++,
    );

    // Sorted descending by studyMs: row 0 is História (2h), row 1 is Matemática (1h).
    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle();

    // Duplicate of the other subject (Matemática) is rejected.
    await tester.enterText(find.byType(TextField), '  matemática  ');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
    await tester.pumpAndSettle();
    expect(updateCalls, equals(0));
    expect(find.byType(AlertDialog), findsOneWidget);

    // Empty name is rejected.
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
    await tester.pumpAndSettle();
    expect(updateCalls, equals(0));
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}
