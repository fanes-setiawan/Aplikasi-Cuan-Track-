import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import 'package:cuan_track/features/payment_method/presentation/bloc/payment_method_bloc.dart';
import 'package:cuan_track/features/payment_method/presentation/bloc/payment_method_event.dart';
import 'package:cuan_track/features/payment_method/presentation/bloc/payment_method_state.dart';
import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/fintech_components.dart';
import 'add_payment_method_screen.dart';
import 'payment_selection_sheet.dart';

class PaymentMethodsScreen extends StatefulWidget {
  const PaymentMethodsScreen({super.key});

  @override
  State<PaymentMethodsScreen> createState() => _PaymentMethodsScreenState();
}

class _PaymentMethodsScreenState extends State<PaymentMethodsScreen> {
  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      context.read<PaymentMethodBloc>().add(LoadPaymentMethods(user.uid));
    }
  }

  String _formatCurrency(double amount) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(amount);
  }

  Future<void> _openAddFlow(BuildContext context) async {
    final String? selectedProvider = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const PaymentSelectionSheet(),
    );

    if (selectedProvider != null && context.mounted) {
      Navigator.push(
        context,
        AppMotion.route(AddPaymentMethodScreen(providerName: selectedProvider)),
      );
    }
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
          leading: IconButton(
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.textPrimary,
              size: AppDimens.iconM,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          centerTitle: true,
          title: Text('Metode Pembayaran', style: AppStyles.heading3),
        ),
        body: BlocBuilder<PaymentMethodBloc, PaymentMethodState>(
          builder: (context, state) {
            if (state is PaymentMethodLoading ||
                state is PaymentMethodInitial) {
              return Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            } else if (state is PaymentMethodError) {
              return Center(
                child: EmptyState(
                  title: 'Gagal memuat metode',
                  subtitle: state.message,
                ),
              );
            } else if (state is PaymentMethodLoaded) {
              final methods = state.paymentMethods;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppDimens.screenHorizontal,
                  AppDimens.sm,
                  AppDimens.screenHorizontal,
                  AppDimens.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FintechSectionHeader(
                      title: 'Daftar Metode',
                      trailing: FintechStatusBadge(
                        label: '${methods.length} aktif',
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: AppDimens.s12),
                    if (methods.isEmpty)
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSection,
                          borderRadius: BorderRadius.circular(
                            AppDimens.radiusXL,
                          ),
                        ),
                        child: EmptyState(
                          title: 'Belum ada metode pembayaran',
                          subtitle:
                              'Tambahkan dompet tunai, rekening bank, atau e-wallet Anda.',
                          actionLabel: 'Tambah Metode Baru',
                          onAction: () => _openAddFlow(context),
                        ),
                      )
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSection,
                          borderRadius: BorderRadius.circular(
                            AppDimens.radiusXL,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(
                            AppDimens.radiusXL,
                          ),
                          child: Column(
                            children: methods.asMap().entries.map((entry) {
                              final idx = entry.key;
                              final method = entry.value;
                              final isLast = idx == methods.length - 1;
                              return Column(
                                children: [
                                  _buildPaymentMethodRow(
                                    icon: _getIconForType(method.iconPath),
                                    name: method.name,
                                    type: method.type,
                                    amount: _formatCurrency(method.balance),
                                  ),
                                  if (!isLast)
                                    const FintechHairlineDivider(indent: 68),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    const SizedBox(height: AppDimens.lg),
                    CustomButton(
                      text: 'Tambah Metode Baru',
                      usePill: true,
                      height: AppDimens.buttonHeightL,
                      gradient: AppColors.primaryButtonGradient,
                      icon: Icon(
                        Icons.add_rounded,
                        color: AppColors.onPrimary,
                        size: 20,
                      ),
                      onPressed: () => _openAddFlow(context),
                    ),
                  ],
                ),
              );
            }
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }

  IconData _getIconForType(String typeOrPath) {
    if (typeOrPath.contains('wallet')) {
      return Icons.account_balance_wallet_outlined;
    } else if (typeOrPath.contains('bank')) {
      return Icons.account_balance_outlined;
    } else if (typeOrPath.contains('credit')) {
      return Icons.credit_card_outlined;
    } else {
      return Icons.payments_outlined;
    }
  }

  Widget _buildPaymentMethodRow({
    required IconData icon,
    required String name,
    required String type,
    required String amount,
  }) {
    return Padding(
      padding: const EdgeInsets.all(AppDimens.md),
      child: Row(
        children: [
          FintechIconBadge(
            icon: icon,
            color: AppColors.primary,
            size: 42,
            iconSize: 20,
            isCircle: true,
          ),
          const SizedBox(width: AppDimens.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  type,
                  style: AppStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppDimens.sm),
          Text(
            amount,
            style: AppStyles.figureCompact.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
