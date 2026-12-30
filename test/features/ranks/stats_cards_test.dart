import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:desky/core/localization/app_translation.dart';
import 'package:desky/features/ranks/stats_derivations.dart';
import 'package:desky/features/ranks/widgets/cumulative_and_quarter.dart';
import 'package:desky/features/ranks/widgets/stats_summary_cards.dart';

const int _min = 60000;

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1280, 900);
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
        theme: ThemeData(splashFactory: InkRipple.splashFactory),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  group('StatsComparisonCard', () {
    testWidgets('mostra estado vazio claro sem nenhum dado', (tester) async {
      await _pump(
        tester,
        StatsComparisonCard(
          comparisons: StatsDerivations.comparePeriods({}, now: DateTime(2026, 11, 11)),
        ),
      );

      expect(find.text('Comparisons'), findsOneWidget);
      expect(find.text('No data in the compared periods.'), findsOneWidget);
    });

    testWidgets('mostra as tres comparacoes quando ha dados', (tester) async {
      final byDay = {
        '2026-11-11': 60 * _min,
        '2026-11-10': 30 * _min,
      };

      await _pump(
        tester,
        StatsComparisonCard(
          comparisons: StatsDerivations.comparePeriods(byDay, now: DateTime(2026, 11, 11)),
        ),
      );

      expect(find.text('Today vs yesterday'), findsOneWidget);
      expect(find.text('This week vs last week'), findsOneWidget);
      expect(find.text('This month vs last month'), findsOneWidget);
      expect(find.text('No data in the compared periods.'), findsNothing);
      // 60min contra 30min -> +100%.
      expect(find.text('+100%'), findsWidgets);
    });
  });

  group('StatsMaximaCard', () {
    testWidgets('mostra estado vazio sem dia com estudo', (tester) async {
      await _pump(
        tester,
        StatsMaximaCard(maxima: StatsDerivations.maxima({})),
      );

      expect(find.text('Records'), findsOneWidget);
      expect(
        find.text('No study day yet to compute records.'),
        findsOneWidget,
      );
    });

    testWidgets('mostra os recordes quando ha dados', (tester) async {
      await _pump(
        tester,
        StatsMaximaCard(
          maxima: StatsDerivations.maxima({'2026-11-10': 200 * _min}),
        ),
      );

      expect(find.text('Best day'), findsOneWidget);
      expect(find.text('2026-11-10'), findsOneWidget);
      expect(find.textContaining('Study days in the period'), findsOneWidget);
    });
  });

  group('CumulativeSubjectCard', () {
    testWidgets('mostra estado vazio sem materias', (tester) async {
      await _pump(
        tester,
        CumulativeSubjectCard(
          series: StatsDerivations.cumulativeBySubject({}),
        ),
      );

      expect(find.text('Cumulative time by subject'), findsOneWidget);
      expect(
        find.text('No sessions in this period to add up by subject.'),
        findsOneWidget,
      );
    });

    testWidgets('renderiza a serie quando ha materias', (tester) async {
      await _pump(
        tester,
        CumulativeSubjectCard(
          series: StatsDerivations.cumulativeBySubject({
            '2026-11-09': {'Matemática': 30 * _min},
            '2026-11-10': {'Matemática': 30 * _min},
          }),
        ),
      );

      expect(find.text('Cumulative time by subject'), findsOneWidget);
      expect(
        find.text('No sessions in this period to add up by subject.'),
        findsNothing,
      );
      expect(find.text('Matemática'), findsOneWidget);
    });
  });

  group('QuarterlyCalendar', () {
    testWidgets('mostra estado vazio em trimestre sem dados', (tester) async {
      await _pump(
        tester,
        QuarterlyCalendar(
          quarterDays: StatsDerivations.quarterDays({}, month: DateTime(2026, 11)),
          month: DateTime(2026, 11),
          onMonthChanged: (_) {},
        ),
      );

      expect(find.text('Quarterly calendar'), findsOneWidget);
      expect(find.text('No study days this quarter.'), findsOneWidget);
      expect(find.text('T4 2026'), findsOneWidget);
    });

    testWidgets('navega entre trimestres', (tester) async {
      DateTime? changed;
      await _pump(
        tester,
        QuarterlyCalendar(
          quarterDays: StatsDerivations.quarterDays(
            {'2026-11-11': 30 * _min},
            month: DateTime(2026, 11),
          ),
          month: DateTime(2026, 11),
          onMonthChanged: (month) => changed = month,
        ),
      );

      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pump();

      expect(changed, isNotNull);
      expect(changed!.month, equals(2));
      expect(changed!.year, equals(2027));
    });
  });
}