// ignore_for_file: deprecated_member_use

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../domain/entities/debt_entity.dart';
import '../bloc/debt_bloc.dart';
import '../bloc/debt_event.dart';

class AddDebtScreen extends StatefulWidget {
  final DebtEntity? debt;
  final String? userIdOverride;

  const AddDebtScreen({super.key, this.debt, this.userIdOverride});

  @override
  State<AddDebtScreen> createState() => _AddDebtScreenState();
}

class _AddDebtScreenState extends State<AddDebtScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _titleController = TextEditingController();
  DateTime? _selectedDeadline;
  DateTime? _selectedStartDate;
  String _selectedType = 'hutang';

  bool _isInstallment = false;
  final _monthsController = TextEditingController();
  final _monthlyPaymentController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedStartDate = widget.debt?.startDate ?? DateTime.now();
    if (widget.debt != null) {
      final formatter = NumberFormat.decimalPattern('id_ID');
      _nameController.text = widget.debt!.personName;
      _amountController.text = formatter.format(widget.debt!.amount.toInt());
      _descriptionController.text = widget.debt!.description;
      _titleController.text = widget.debt!.title;
      _selectedDeadline = widget.debt!.dueDate;
      _selectedType = widget.debt!.type;
      _isInstallment = widget.debt!.isInstallment;
      if (_isInstallment) {
        _monthsController.text = widget.debt!.totalMonths.toString();
        _monthlyPaymentController.text = formatter.format(
          widget.debt!.monthlyPayment.toInt(),
        );
      }
    }
    _monthsController.addListener(_calculateTotalAmount);
    _monthlyPaymentController.addListener(_calculateTotalAmount);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _descriptionController.dispose();
    _titleController.dispose();
    _monthsController.dispose();
    _monthlyPaymentController.dispose();
    super.dispose();
  }

  void _calculateTotalAmount() {
    if (!_isInstallment) return;
    final months = int.tryParse(_monthsController.text) ?? 0;
    final monthlyVal = _monthlyPaymentController.text.replaceAll(
      RegExp(r'[^0-9]'),
      '',
    );
    final monthlyPayment = int.tryParse(monthlyVal) ?? 0;

    if (months > 0 && monthlyPayment > 0) {
      final total = months * monthlyPayment;
      final formatter = NumberFormat.decimalPattern('id_ID');
      setState(() {
        _amountController.text = formatter.format(total);
      });
    }
  }

  void _saveDebt() {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedDeadline == null) {
      AppHelpers.showSnackBar(
        context,
        'Silakan pilih tenggat waktu pembayaran',
        isError: true,
      );
      return;
    }

    final userId =
        widget.userIdOverride ?? FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;

    final numericAmount = _amountController.text.replaceAll(
      RegExp(r'[^0-9]'),
      '',
    );
    final amount = double.tryParse(numericAmount) ?? 0;
    if (amount <= 0) {
      AppHelpers.showSnackBar(
        context,
        'Nominal harus lebih dari Rp 0',
        isError: true,
      );
      return;
    }

    int totalMonths = 0;
    double monthlyPayment = 0.0;

    if (_isInstallment) {
      totalMonths = int.tryParse(_monthsController.text) ?? 0;
      final numericMonthly = _monthlyPaymentController.text.replaceAll(
        RegExp(r'[^0-9]'),
        '',
      );
      monthlyPayment = double.tryParse(numericMonthly) ?? 0.0;
    }

    final existingPaidMonths =
        widget.debt?.paidInstallmentMonths ?? const <int>[];
    final normalizedPaidMonths = _isInstallment && totalMonths > 0
        ? (existingPaidMonths
              .where((i) => i >= 0 && i < totalMonths)
              .toSet()
              .toList()
            ..sort())
        : (List<int>.from(existingPaidMonths)..sort());

    final double preservedPaidAmount;
    final bool preservedIsPaid;
    if (_isInstallment && totalMonths > 0 && monthlyPayment > 0) {
      final effectiveTotal = totalMonths * monthlyPayment;
      preservedPaidAmount = normalizedPaidMonths.isNotEmpty
          ? (normalizedPaidMonths.length * monthlyPayment).clamp(
              0.0,
              effectiveTotal,
            )
          : (widget.debt?.paidAmount ?? 0).clamp(0.0, effectiveTotal);
      preservedIsPaid = normalizedPaidMonths.length >= totalMonths;
    } else {
      preservedPaidAmount = (widget.debt?.paidAmount ?? 0).clamp(0.0, amount);
      preservedIsPaid =
          (widget.debt?.isPaid ?? false) ||
          (amount > 0 && preservedPaidAmount >= amount);
    }

    final debt = DebtEntity(
      id: widget.debt?.id ?? const Uuid().v4(),
      personName: _nameController.text.trim(),
      type: _selectedType,
      amount: amount,
      paidAmount: preservedPaidAmount,
      dueDate: _selectedDeadline!,
      startDate: _selectedStartDate,
      isPaid: preservedIsPaid,
      description: _descriptionController.text.trim(),
      title: _titleController.text.trim(),
      isInstallment: _isInstallment,
      totalMonths: totalMonths,
      paidInstallmentMonths: normalizedPaidMonths,
      monthlyPayment: monthlyPayment,
    );

    if (widget.debt != null) {
      context.read<DebtBloc>().add(UpdateDebt(userId, debt));
    } else {
      context.read<DebtBloc>().add(AddDebt(userId, debt));
    }
    Navigator.pop(context);
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate:
          _selectedDeadline ?? DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime.now().subtract(const Duration(days: 365 * 5)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 10)),
    );
    if (date != null && mounted) {
      setState(() => _selectedDeadline = date);
    }
  }

  Future<void> _pickStartDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedStartDate ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365 * 5)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 10)),
    );
    if (date != null && mounted) {
      setState(() => _selectedStartDate = date);
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isEdit = widget.debt != null;

    return AppCanvasBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            isEdit ? 'Edit Catatan' : 'Catat Hutang / Piutang',
            style: AppStyles.heading3,
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          leading: IconButton(
            icon: Icon(Icons.close_rounded, color: AppColors.textPrimary),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppDimens.screenHorizontal,
                  AppDimens.sm,
                  AppDimens.screenHorizontal,
                  AppDimens.lg,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FintechSegmentedControl(
                        labels: const ['Hutang Saya', 'Piutang (Dipinjam)'],
                        selectedIndex: _selectedType == 'hutang' ? 0 : 1,
                        onChanged: (idx) {
                          setState(
                            () =>
                                _selectedType = idx == 0 ? 'hutang' : 'piutang',
                          );
                        },
                      ),
                      const SizedBox(height: AppDimens.lg),
                      Text(
                        'JUDUL CATATAN (OPSIONAL)',
                        style: AppStyles.caption.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.9,
                        ),
                      ),
                      const SizedBox(height: AppDimens.sm),
                      TextFormField(
                        controller: _titleController,
                        style: AppStyles.bodyText,
                        decoration: const InputDecoration(
                          hintText: 'Cth: Cicilan Motor, Pinjaman Bank...',
                        ),
                      ),
                      const SizedBox(height: AppDimens.md),
                      Text(
                        'NAMA ORANG / PIHAK',
                        style: AppStyles.caption.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.9,
                        ),
                      ),
                      const SizedBox(height: AppDimens.sm),
                      TextFormField(
                        controller: _nameController,
                        style: AppStyles.bodyText,
                        decoration: const InputDecoration(
                          hintText: 'Cth: Budi, Andi, Bank BRI...',
                        ),
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                            ? 'Nama wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: AppDimens.md),
                      Text(
                        _isInstallment
                            ? 'TOTAL NOMINAL (OTOMATIS)'
                            : 'NOMINAL TOTAL',
                        style: AppStyles.caption.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.9,
                        ),
                      ),
                      const SizedBox(height: AppDimens.sm),
                      TextFormField(
                        controller: _amountController,
                        readOnly: _isInstallment,
                        keyboardType: TextInputType.number,
                        inputFormatters: [CurrencyFormatter()],
                        style: AppStyles.figureMedium.copyWith(
                          color: _isInstallment
                              ? AppColors.textSecondary
                              : AppColors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          prefixText: 'Rp ',
                          hintText: '0',
                          fillColor: _isInstallment
                              ? AppColors.surfaceCard
                              : AppColors.surfaceElevated,
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Nominal wajib diisi';
                          }
                          final parsed = double.tryParse(
                            value.replaceAll(RegExp(r'[^0-9]'), ''),
                          );
                          if (parsed == null || parsed <= 0) {
                            return 'Nominal harus lebih dari 0';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppDimens.md),
                      FintechCard(
                        radius: AppDimens.radiusL,
                        child: Row(
                          children: [
                            FintechIconBadge(
                              icon: Icons.event_repeat_rounded,
                              color: AppColors.primary,
                              size: 38,
                              iconSize: 19,
                            ),
                            const SizedBox(width: AppDimens.s12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Catat Sebagai Cicilan',
                                    style: AppStyles.bodyMedium,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Aktifkan jadwal pembayaran per bulan',
                                    style: AppStyles.caption,
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: _isInstallment,
                              activeThumbColor: AppColors.onPrimary,
                              activeTrackColor: AppColors.primary,
                              onChanged: (val) {
                                setState(() {
                                  _isInstallment = val;
                                  if (!val) {
                                    _monthsController.clear();
                                    _monthlyPaymentController.clear();
                                  }
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                      if (_isInstallment) ...[
                        const SizedBox(height: AppDimens.md),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'TENOR (BULAN)',
                                    style: AppStyles.caption.copyWith(
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(height: AppDimens.sm),
                                  TextFormField(
                                    controller: _monthsController,
                                    keyboardType: TextInputType.number,
                                    style: AppStyles.figureMedium,
                                    decoration: const InputDecoration(
                                      hintText: 'Cth: 12',
                                    ),
                                    validator: (value) {
                                      if (_isInstallment &&
                                          (value == null ||
                                              value.trim().isEmpty ||
                                              (int.tryParse(value) ?? 0) <=
                                                  0)) {
                                        return 'Tenor wajib > 0';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppDimens.s12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'CICILAN / BULAN',
                                    style: AppStyles.caption.copyWith(
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(height: AppDimens.sm),
                                  TextFormField(
                                    controller: _monthlyPaymentController,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [CurrencyFormatter()],
                                    style: AppStyles.figureMedium,
                                    decoration: const InputDecoration(
                                      prefixText: 'Rp ',
                                      hintText: '0',
                                    ),
                                    validator: (value) {
                                      if (_isInstallment &&
                                          (value == null ||
                                              value.trim().isEmpty)) {
                                        return 'Cicilan wajib diisi';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppDimens.md),
                        Text(
                          'TANGGAL MULAI CICILAN',
                          style: AppStyles.caption.copyWith(
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.9,
                          ),
                        ),
                        const SizedBox(height: AppDimens.sm),
                        _buildDateCard(
                          date: _selectedStartDate,
                          placeholder: 'Pilih Tanggal Mulai',
                          onTap: _pickStartDate,
                        ),
                      ],
                      const SizedBox(height: AppDimens.md),
                      Text(
                        'TENGGAT WAKTU PEMBAYARAN',
                        style: AppStyles.caption.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.9,
                        ),
                      ),
                      const SizedBox(height: AppDimens.sm),
                      _buildDateCard(
                        date: _selectedDeadline,
                        placeholder: 'Pilih Tanggal Jatuh Tempo',
                        onTap: _pickDate,
                      ),
                      const SizedBox(height: AppDimens.md),
                      Text(
                        'KETERANGAN (OPSIONAL)',
                        style: AppStyles.caption.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.9,
                        ),
                      ),
                      const SizedBox(height: AppDimens.sm),
                      TextFormField(
                        controller: _descriptionController,
                        maxLines: 2,
                        minLines: 1,
                        style: AppStyles.bodyText,
                        decoration: const InputDecoration(
                          hintText: 'Cth: Pinjaman modal, kebutuhan rumah...',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimens.screenHorizontal,
                  AppDimens.sm,
                  AppDimens.screenHorizontal,
                  AppDimens.md,
                ),
                child: Column(
                  children: [
                    CustomButton(
                      text: isEdit ? 'Simpan Perubahan' : 'Simpan Catatan',
                      usePill: true,
                      height: AppDimens.buttonHeightL,
                      gradient: AppColors.primaryButtonGradient,
                      onPressed: _saveDebt,
                    ),
                    const SizedBox(height: AppDimens.xs),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          'Batal',
                          style: AppStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateCard({
    required DateTime? date,
    required String placeholder,
    required VoidCallback onTap,
  }) {
    return FintechCard(
      onTap: onTap,
      radius: AppDimens.radiusM,
      padding: const EdgeInsets.all(AppDimens.md),
      child: Row(
        children: [
          FintechIconBadge(
            icon: Icons.calendar_today_rounded,
            color: AppColors.primary,
            size: 36,
            iconSize: 17,
          ),
          const SizedBox(width: AppDimens.s12),
          Expanded(
            child: Text(
              date != null
                  ? DateFormat('dd MMMM yyyy', 'id_ID').format(date)
                  : placeholder,
              style: AppStyles.bodyMedium.copyWith(
                color: date != null
                    ? AppColors.textPrimary
                    : AppColors.textMuted,
              ),
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ],
      ),
    );
  }
}
