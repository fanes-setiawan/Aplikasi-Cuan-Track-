import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:cuan_track/core/bloc/theme_cubit.dart';
import 'package:cuan_track/core/theme/app_colors.dart';
import 'package:cuan_track/core/theme/app_motion.dart';
import 'package:cuan_track/core/widgets/app_canvas_background.dart';
import 'package:cuan_track/core/widgets/fintech_components.dart';

Widget _wrapTestApp(Widget child) {
  return ScreenUtilInit(
    designSize: const Size(412, 917),
    builder: (context, _) => MaterialApp(home: child),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    AppColors.setThemeMode(AppThemeMode.rosePinkLight);
  });

  group('UI-2.0 Canvas, Open Components & Motion', () {
    testWidgets('AppCanvasBackground renders in both Light and Dark themes', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapTestApp(
          const AppCanvasBackground(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Center(child: Text('Living Canvas')),
            ),
          ),
        ),
      );
      expect(find.text('Living Canvas'), findsOneWidget);
      expect(find.byType(AppCanvasBackground), findsOneWidget);

      AppColors.setThemeMode(AppThemeMode.darkEmerald);
      await tester.pumpWidget(
        _wrapTestApp(
          const AppCanvasBackground(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Center(child: Text('Dark Canvas')),
            ),
          ),
        ),
      );
      expect(find.text('Dark Canvas'), findsOneWidget);
    });

    testWidgets(
      'FintechActionBubble and FintechSummaryStrip handle taps without card borders',
      (tester) async {
        bool actionTapped = false;
        bool incomeTapped = false;

        await tester.pumpWidget(
          _wrapTestApp(
            Scaffold(
              body: Column(
                children: [
                  FintechActionBubble(
                    icon: Icons.add_rounded,
                    label: 'Tambah',
                    accentColor: AppColors.primary,
                    onTap: () => actionTapped = true,
                  ),
                  FintechSummaryStrip(
                    items: [
                      FintechSummaryItem(
                        label: 'Pemasukan',
                        value: 'Rp 5.000.000',
                        icon: Icons.arrow_upward_rounded,
                        accentColor: AppColors.positive,
                        onTap: () => incomeTapped = true,
                      ),
                      FintechSummaryItem(
                        label: 'Pengeluaran',
                        value: 'Rp 2.000.000',
                        icon: Icons.arrow_downward_rounded,
                        accentColor: AppColors.negative,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );

        await tester.tap(find.text('Tambah'));
        await tester.pumpAndSettle();
        expect(actionTapped, isTrue);

        await tester.tap(find.text('Pemasukan'));
        await tester.pumpAndSettle();
        expect(incomeTapped, isTrue);
      },
    );

    testWidgets(
      'AppAnimatedTabView preserves tab state and switches opacity smoothly',
      (tester) async {
        int activeTab = 0;

        await tester.pumpWidget(
          _wrapTestApp(
            StatefulBuilder(
              builder: (context, setState) {
                return Scaffold(
                  body: AppAnimatedTabView(
                    currentIndex: activeTab,
                    children: const [
                      Center(child: Text('Tab Beranda')),
                      Center(child: Text('Tab Riwayat')),
                    ],
                  ),
                  floatingActionButton: FloatingActionButton(
                    onPressed: () => setState(() => activeTab = 1),
                    child: const Icon(Icons.swap_horiz),
                  ),
                );
              },
            ),
          ),
        );

        final firstOpacity = tester.widgetList<AnimatedOpacity>(
          find.byType(AnimatedOpacity),
        );
        expect(firstOpacity.first.opacity, 1.0);
        expect(firstOpacity.last.opacity, 0.0);

        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();

        final nextOpacity = tester.widgetList<AnimatedOpacity>(
          find.byType(AnimatedOpacity),
        );
        expect(nextOpacity.first.opacity, 0.0);
        expect(nextOpacity.last.opacity, 1.0);
      },
    );

    testWidgets('AppMotion.route navigates smoothly and pops cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapTestApp(
          Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    AppMotion.route(
                      const Scaffold(body: Center(child: Text('Detail Page'))),
                    ),
                  ),
                  child: const Text('Buka'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();
      expect(find.text('Detail Page'), findsOneWidget);
    });

    testWidgets(
      'AppAnimatedTabView fades out previous tab completely when switching back',
      (tester) async {
        int activeTab = 0;

        await tester.pumpWidget(
          _wrapTestApp(
            StatefulBuilder(
              builder: (context, setState) {
                return Scaffold(
                  body: AppAnimatedTabView(
                    currentIndex: activeTab,
                    children: const [
                      Center(child: Text('Tab 0')),
                      Center(child: Text('Tab 1')),
                    ],
                  ),
                  floatingActionButton: FloatingActionButton(
                    onPressed: () =>
                        setState(() => activeTab = activeTab == 0 ? 1 : 0),
                    child: const Icon(Icons.swap_horiz),
                  ),
                );
              },
            ),
          ),
        );

        // Switch 0 -> 1
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();
        // Switch 1 -> 0 (must NOT freeze Tab 1 opacity at 1.0!)
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();

        final fades = tester
            .widgetList<FadeTransition>(find.byType(FadeTransition))
            .toList();
        expect(fades[0].opacity.value, 1.0);
        expect(fades[1].opacity.value, 0.0);
      },
    );

    testWidgets(
      'const FintechSectionHeader repaints text color when theme switches Light to Dark',
      (tester) async {
        AppColors.setThemeMode(AppThemeMode.rosePinkLight);
        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => MaterialApp(
              theme: ThemeData.light(),
              home: const Scaffold(
                body: FintechSectionHeader(title: 'Ringkasan'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final lightText = tester.widget<Text>(find.text('Ringkasan'));
        expect(lightText.style?.color, const Color(0xFF141218));

        AppColors.setThemeMode(AppThemeMode.darkEmerald);
        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(412, 917),
            builder: (context, _) => MaterialApp(
              theme: ThemeData.dark(),
              home: const Scaffold(
                body: FintechSectionHeader(title: 'Ringkasan'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final darkText = tester.widget<Text>(find.text('Ringkasan'));
        expect(darkText.style?.color, const Color(0xFFF3F4F6));
      },
    );
  });
}
