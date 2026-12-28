import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/pdf_report_generator.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/app_shimmer.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../../../injection_container.dart' as di;
import '../bloc/history_bloc.dart';
import '../bloc/history_event.dart';
import '../bloc/history_state.dart';

class AllTimeReportScreen extends StatelessWidget {
  const AllTimeReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<HistoryBloc>(
      create: (_) => di.sl<HistoryBloc>(),
      child: const _AllTimeReportView(),
    );
  }
}

class _AllTimeReportView extends StatefulWidget {
  const _AllTimeReportView();

  @override
  State<_AllTimeReportView> createState() => _AllTimeReportViewState();
}

class _AllTimeReportViewState extends State<_AllTimeReportView> {
  String _userId = '';
  String _userName = 'User';

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _userId = user.uid;
      final rawName = user.displayName?.trim();
      _userName = (rawName != null && rawName.isNotEmpty)
          ? rawName
          : (user.email?.split('@').first ?? 'Pengguna Cuan Track');
      context.read<HistoryBloc>().add(LoadAllTimeTransactionsEvent(_userId));
    }
  }

  String _formatCurrency(double amount) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(amount);
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return AppCanvasBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          leading: IconButton(
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.textPrimary,
              size: AppDimens.iconM,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text('Laporan Keuangan', style: AppStyles.heading2),
        ),
        body: BlocBuilder<HistoryBloc, HistoryState>(
          builder: (context, state) {
            if (state is HistoryInitial || state is HistoryLoading) {
              return _buildShimmerLoading();
            }

            if (state is HistoryError) {
              return Center(
                child: EmptyState(
                  title: 'Gagal memuat laporan',
                  subtitle: state.message,
                  actionLabel: 'Coba lagi',
                  onAction: () {
                    if (_userId.isNotEmpty) {
                      context.read<HistoryBloc>().add(
                        LoadAllTimeTransactionsEvent(_userId),
                      );
                    }
                  },
                ),
              );
            }

            if (state is AllTimeHistoryLoaded) {
              final net = state.totalIncome - state.totalExpense;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppDimens.screenHorizontal,
                      AppDimens.xs,
                      AppDimens.screenHorizontal,
                      AppDimens.s12,
                    ),
                    child: Column(
                      children: [
                        FintechCard(
                          padding: const EdgeInsets.all(AppDimens.md),
                          gradient: AppColors.cardTonalGradient,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Ringkasan Sepanjang Masa',
                                    style: AppStyles.caption,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _formatCurrency(net),
                                    style: AppStyles.figureLarge.copyWith(
                                      color: net >= 0
                                          ? AppColors.positive
                                          : AppColors.negative,
                                    ),
                                  ),
                                ],
                              ),
                              FintechStatusBadge(
                                label: '${state.transactions.length} transaksi',
                                color: AppColors.primary,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppDimens.sm),
                        Row(
                          children: [
                            Expanded(
                              child: FintechMetricTile(
                                label: 'Total Pemasukan',
                                value: _formatCurrency(state.totalIncome),
                                icon: Icons.arrow_upward_rounded,
                                accentColor: AppColors.positive,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FintechMetricTile(
                                label: 'Total Pengeluaran',
                                value: _formatCurrency(state.totalExpense),
                                icon: Icons.arrow_downward_rounded,
                                accentColor: AppColors.negative,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(AppDimens.radiusXL),
                      ),
                      child: PdfPreview(
                        build: (format) =>
                            PdfReportGenerator.generateAllTimeReportBytes(
                              _userName,
                              state.transactions,
                              state.totalIncome,
                              state.totalExpense,
                            ),
                        allowPrinting: true,
                        allowSharing: true,
                        canChangePageFormat: false,
                        canChangeOrientation: false,
                        canDebug: false,
                        pdfFileName:
                            'Laporan_Keuangan_AllTime_${_userName.replaceAll(' ', '_')}.pdf',
                        loadingWidget: _buildShimmerLoading(),
                        pdfPreviewPageDecoration: const BoxDecoration(
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }

            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }

  Widget _buildShimmerLoading() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppDimens.screenHorizontal),
      child: AppShimmer(
        child: Column(
          children: [
            AppShimmer.rectangular(
              height: 82,
              borderRadius: AppDimens.radiusCard,
            ),
            const SizedBox(height: AppDimens.sm),
            Row(
              children: [
                Expanded(
                  child: AppShimmer.rectangular(
                    height: 84,
                    borderRadius: AppDimens.radiusL,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppShimmer.rectangular(
                    height: 84,
                    borderRadius: AppDimens.radiusL,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimens.lg),
            AppShimmer.rectangular(
              height: 360,
              borderRadius: AppDimens.radiusCard,
            ),
          ],
        ),
      ),
    );
  }
}
