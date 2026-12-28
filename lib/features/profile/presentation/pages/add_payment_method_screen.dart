import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:cuan_track/features/payment_method/domain/entities/payment_method_entity.dart';
import 'package:cuan_track/features/payment_method/presentation/bloc/payment_method_bloc.dart';
import 'package:cuan_track/features/payment_method/presentation/bloc/payment_method_event.dart';
import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../core/widgets/fintech_components.dart';

class AddPaymentMethodScreen extends StatefulWidget {
  final String providerName;

  const AddPaymentMethodScreen({super.key, required this.providerName});

  @override
  State<AddPaymentMethodScreen> createState() => _AddPaymentMethodScreenState();
}

class _AddPaymentMethodScreenState extends State<AddPaymentMethodScreen> {
  final _nameController = TextEditingController();
  final _numberController = TextEditingController();
  final _balanceController = TextEditingController();
  bool _isDefault = false;

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    _balanceController.dispose();
    super.dispose();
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
          title: Text('Detail Metode', style: AppStyles.heading3),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppDimens.screenHorizontal,
            AppDimens.sm,
            AppDimens.screenHorizontal,
            AppDimens.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(AppDimens.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSection,
                  borderRadius: BorderRadius.circular(AppDimens.radiusXL),
                ),
                child: Row(
                  children: [
                    FintechIconBadge(
                      icon: Icons.account_balance_outlined,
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
                          Text('Penyedia Terpilih', style: AppStyles.caption),
                          const SizedBox(height: 2),
                          Text(
                            widget.providerName,
                            style: AppStyles.bodyMedium.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        'Ubah',
                        style: AppStyles.caption.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppDimens.lg),
              const FintechSectionHeader(title: 'Informasi Akun'),
              const SizedBox(height: AppDimens.s12),
              Container(
                padding: const EdgeInsets.all(AppDimens.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSection,
                  borderRadius: BorderRadius.circular(AppDimens.radiusXL),
                ),
                child: Column(
                  children: [
                    CustomTextField(
                      label: 'Nama Akun',
                      hintText: 'Contoh: Tabungan Utama, GoPay Pribadi',
                      controller: _nameController,
                      fillColor: AppColors.surfaceCard,
                      textColor: AppColors.textPrimary,
                      labelColor: AppColors.textSecondary,
                      borderColor: AppColors.hairline,
                    ),
                    const SizedBox(height: AppDimens.md),
                    CustomTextField(
                      label: 'Nomor Rekening / ID (Opsional)',
                      hintText: 'Nomor rekening atau ID akun Anda',
                      controller: _numberController,
                      keyboardType: TextInputType.number,
                      fillColor: AppColors.surfaceCard,
                      textColor: AppColors.textPrimary,
                      labelColor: AppColors.textSecondary,
                      borderColor: AppColors.hairline,
                    ),
                    const SizedBox(height: AppDimens.md),
                    CustomTextField(
                      label: 'Saldo Awal',
                      hintText: '0',
                      controller: _balanceController,
                      keyboardType: TextInputType.number,
                      fillColor: AppColors.surfaceCard,
                      textColor: AppColors.textPrimary,
                      labelColor: AppColors.textSecondary,
                      borderColor: AppColors.hairline,
                      prefix: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Text(
                          'Rp',
                          style: AppStyles.bodyMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppDimens.md),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.md,
                  vertical: AppDimens.s12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSection,
                  borderRadius: BorderRadius.circular(AppDimens.radiusXL),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Jadikan Metode Utama',
                            style: AppStyles.bodyMedium.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Gunakan otomatis saat mencatat transaksi',
                            style: AppStyles.caption.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _isDefault,
                      onChanged: (val) => setState(() => _isDefault = val),
                      activeThumbColor: AppColors.onPrimary,
                      activeTrackColor: AppColors.primary,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppDimens.xl),
              CustomButton(
                text: 'Simpan Metode Pembayaran',
                usePill: true,
                height: AppDimens.buttonHeightL,
                gradient: AppColors.primaryButtonGradient,
                onPressed: () {
                  final user = FirebaseAuth.instance.currentUser;
                  if (user == null) {
                    AppHelpers.showSnackBar(
                      context,
                      'Anda belum login',
                      isError: true,
                    );
                    return;
                  }

                  if (_nameController.text.isEmpty) {
                    AppHelpers.showSnackBar(
                      context,
                      'Nama akun harus diisi',
                      isError: true,
                    );
                    return;
                  }

                  String type = 'Tunai';
                  String iconPath = 'payments_outlined';
                  if (widget.providerName.toLowerCase().contains('bank')) {
                    type = 'Bank';
                    iconPath = 'account_balance';
                  } else if (widget.providerName.toLowerCase().contains(
                        'gopay',
                      ) ||
                      widget.providerName.toLowerCase().contains('ovo') ||
                      widget.providerName.toLowerCase().contains('dana')) {
                    type = 'Dompet Digital';
                    iconPath = 'account_balance_wallet_outlined';
                  }

                  final newMethod = PaymentMethodEntity(
                    id: '',
                    userId: user.uid,
                    name: _nameController.text.trim(),
                    type: type,
                    accountNumber: _numberController.text.trim().isEmpty
                        ? '-'
                        : _numberController.text.trim(),
                    balance:
                        double.tryParse(_balanceController.text.trim()) ?? 0.0,
                    iconPath: iconPath,
                  );

                  context.read<PaymentMethodBloc>().add(
                    AddPaymentMethod(newMethod),
                  );

                  Navigator.pop(context);
                  Navigator.pop(context);
                  AppHelpers.showSnackBar(
                    context,
                    '${_nameController.text} berhasil ditambahkan',
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
