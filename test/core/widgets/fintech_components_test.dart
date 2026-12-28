import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cuan_track/core/theme/app_colors.dart';
import 'package:cuan_track/core/widgets/custom_button.dart';
import 'package:cuan_track/core/widgets/fintech_components.dart';

Widget _wrap(Widget child) {
  return ScreenUtilInit(
    designSize: const Size(412, 917),
    builder: (context, _) => MaterialApp(
      theme: ThemeData.dark(),
      home: Scaffold(
        backgroundColor: AppColors.background,
        body: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Design System Fintech Components', () {
    testWidgets('FintechHeroCard & FintechCard render content and handle tap', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrap(
          Column(
            children: [
              const FintechHeroCard(child: Text('Saldo Total')),
              FintechCard(
                onTap: () => tapped = true,
                child: const Text('Card Body'),
              ),
            ],
          ),
        ),
      );

      expect(find.text('Saldo Total'), findsOneWidget);
      expect(find.text('Card Body'), findsOneWidget);

      await tester.tap(find.text('Card Body'));
      expect(tapped, isTrue);
    });

    testWidgets('FintechSegmentedControl switches index on tap', (
      tester,
    ) async {
      var selected = 0;
      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) {
              return FintechSegmentedControl(
                labels: const ['Pengeluaran', 'Pemasukan'],
                selectedIndex: selected,
                onChanged: (idx) => setState(() => selected = idx),
              );
            },
          ),
        ),
      );

      expect(selected, 0);
      await tester.tap(find.text('Pemasukan'));
      await tester.pumpAndSettle();
      expect(selected, 1);
    });

    testWidgets('FintechSearchBar emits query changes and clears text', (
      tester,
    ) async {
      final controller = TextEditingController();
      String latestQuery = '';

      await tester.pumpWidget(
        _wrap(
          FintechSearchBar(
            controller: controller,
            onChanged: (value) => latestQuery = value,
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'kopi');
      await tester.pump();
      expect(latestQuery, 'kopi');
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      expect(controller.text, isEmpty);
      expect(latestQuery, isEmpty);

      controller.dispose();
    });

    testWidgets(
      'FintechMetricTile, QuickActionTile, CircularGauge, ProgressBar, StatusBadge, and pill CustomButton render',
      (tester) async {
        var actionTapped = false;
        var buttonTapped = false;

        await tester.pumpWidget(
          _wrap(
            SingleChildScrollView(
              child: Column(
                children: [
                  FintechSectionHeader(
                    title: 'Ringkasan Bulan Ini',
                    actionLabel: 'Lihat Detail',
                    onActionTap: () {},
                  ),
                  FintechQuickActionTile(
                    icon: Icons.add_rounded,
                    label: 'Tambah Transaksi',
                    accentColor: AppColors.primary,
                    onTap: () => actionTapped = true,
                  ),
                  FintechMetricTile(
                    label: 'Pemasukan',
                    value: 'Rp 8.500.000',
                    icon: Icons.arrow_upward_rounded,
                    accentColor: AppColors.positive,
                  ),
                  const FintechCircularGauge(
                    progress: 0.78,
                    centerLabel: '78%',
                  ),
                  const FintechProgressBar(progress: 0.7),
                  const FintechStatusBadge(label: 'Beta'),
                  CustomButton(
                    text: 'Mulai Sekarang',
                    usePill: true,
                    gradient: AppColors.primaryButtonGradient,
                    onPressed: () => buttonTapped = true,
                  ),
                ],
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Ringkasan Bulan Ini'), findsOneWidget);
        expect(find.text('Lihat Detail'), findsOneWidget);
        expect(find.text('Tambah Transaksi'), findsOneWidget);
        expect(find.text('Rp 8.500.000'), findsOneWidget);
        expect(find.text('78%'), findsOneWidget);
        expect(find.text('Beta'), findsOneWidget);
        expect(find.text('Mulai Sekarang'), findsOneWidget);

        await tester.tap(find.text('Tambah Transaksi'));
        await tester.tap(find.text('Mulai Sekarang'));
        expect(actionTapped, isTrue);
        expect(buttonTapped, isTrue);
      },
    );

    testWidgets(
      'FintechProgressBar renders cleanly inside IntrinsicHeight + Row without LayoutBuilder assertion',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            const IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: FintechCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Anggaran'),
                          SizedBox(height: 8),
                          FintechProgressBar(progress: 0.65),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(child: FintechCard(child: Text('Utang'))),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Anggaran'), findsOneWidget);
        expect(find.byType(FintechProgressBar), findsOneWidget);
      },
    );
  });
}
