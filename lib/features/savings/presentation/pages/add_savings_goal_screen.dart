// ignore_for_file: deprecated_member_use

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/services/audio_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../domain/entities/savings_goal_entity.dart';
import '../bloc/savings_bloc.dart';
import '../bloc/savings_category_bloc.dart';
import '../bloc/savings_category_event.dart';
import '../bloc/savings_category_state.dart';
import '../bloc/savings_event.dart';
import '../widgets/add_savings_category_sheet.dart';

class AddSavingsGoalScreen extends StatefulWidget {
  final SavingsGoalEntity? goal;
  final bool autoLoad;
  final String? userIdOverride;

  const AddSavingsGoalScreen({
    super.key,
    this.goal,
    this.autoLoad = true,
    this.userIdOverride,
  });

  @override
  State<AddSavingsGoalScreen> createState() => _AddSavingsGoalScreenState();
}

class _AddSavingsGoalScreenState extends State<AddSavingsGoalScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  DateTime? _selectedDeadline;
  String? _selectedCategoryId;
  String? _selectedCategoryName;
  String? _selectedCategoryIcon;
  String? _selectedCategoryColor;

  @override
  void initState() {
    super.initState();
    if (widget.autoLoad) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        context.read<SavingsCategoryBloc>().add(
          LoadSavingsCategories(user.uid),
        );
      }
    }

    if (widget.goal != null) {
      _titleController.text = widget.goal!.title;
      _amountController.text = AppHelpers.formatCurrencyIdr(
        widget.goal!.targetAmount,
      ).replaceAll('Rp', '').trim();
      _selectedDeadline = widget.goal!.deadline;
      _selectedCategoryId = widget.goal!.categoryId;
      _selectedCategoryName = widget.goal!.categoryName;
      _selectedCategoryIcon = widget.goal!.categoryIconName;
      _selectedCategoryColor = widget.goal!.categoryColorHex;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Color _parseColor(String hex) {
    try {
      return Color(int.parse(hex));
    } catch (_) {
      return AppColors.primary;
    }
  }

  void _saveGoal() {
    if (!_formKey.currentState!.validate()) {
      AudioService().playError();
      return;
    }

    if (_selectedDeadline == null) {
      AudioService().playError();
      AppHelpers.showSnackBar(
        context,
        'Silakan pilih tenggat waktu',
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
      AudioService().playError();
      AppHelpers.showSnackBar(
        context,
        'Nominal target harus lebih dari Rp 0',
        isError: true,
      );
      return;
    }

    if (widget.goal != null) {
      final updatedGoal = SavingsGoalEntity(
        id: widget.goal!.id,
        title: _titleController.text.trim(),
        targetAmount: amount,
        currentAmount: widget.goal!.currentAmount,
        deadline: _selectedDeadline!,
        isAchieved: amount <= widget.goal!.currentAmount,
        categoryId: _selectedCategoryId,
        categoryName: _selectedCategoryName,
        categoryIconName: _selectedCategoryIcon,
        categoryColorHex: _selectedCategoryColor,
      );
      context.read<SavingsBloc>().add(UpdateSavingsGoal(userId, updatedGoal));
    } else {
      final goal = SavingsGoalEntity(
        id: const Uuid().v4(),
        title: _titleController.text.trim(),
        targetAmount: amount,
        currentAmount: 0,
        deadline: _selectedDeadline!,
        categoryId: _selectedCategoryId,
        categoryName: _selectedCategoryName,
        categoryIconName: _selectedCategoryIcon,
        categoryColorHex: _selectedCategoryColor,
      );
      context.read<SavingsBloc>().add(AddSavingsGoal(userId, goal));
    }
    AudioService().playSuccess();
    Navigator.pop(context);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = _selectedDeadline != null && _selectedDeadline!.isAfter(now)
        ? _selectedDeadline!
        : now.add(const Duration(days: 30));

    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 10)),
    );

    if (date != null && mounted) {
      setState(() => _selectedDeadline = date);
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isEdit = widget.goal != null;

    return AppCanvasBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            isEdit ? 'Edit Target Tabungan' : 'Buat Target Baru',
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
                      Text(
                        'NAMA TARGET',
                        style: AppStyles.caption.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.9,
                        ),
                      ),
                      const SizedBox(height: AppDimens.sm),
                      TextFormField(
                        controller: _titleController,
                        style: AppStyles.bodyText,
                        decoration: InputDecoration(
                          hintText: 'Cth: Liburan ke Bali, Dana Darurat...',
                          prefixIcon: Icon(
                            Icons.flag_outlined,
                            color: AppColors.textMuted,
                            size: 20,
                          ),
                        ),
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                            ? 'Nama target wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: AppDimens.lg),
                      Text(
                        'NOMINAL TARGET',
                        style: AppStyles.caption.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.9,
                        ),
                      ),
                      const SizedBox(height: AppDimens.sm),
                      TextFormField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [CurrencyFormatter()],
                        style: AppStyles.figureMedium,
                        decoration: const InputDecoration(
                          prefixText: 'Rp ',
                          hintText: '0',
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
                      const SizedBox(height: AppDimens.lg),
                      Text(
                        'TENGGAT WAKTU',
                        style: AppStyles.caption.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.9,
                        ),
                      ),
                      const SizedBox(height: AppDimens.sm),
                      FintechCard(
                        onTap: _pickDate,
                        radius: AppDimens.radiusM,
                        padding: const EdgeInsets.all(AppDimens.md),
                        child: Row(
                          children: [
                            FintechIconBadge(
                              icon: Icons.calendar_today_rounded,
                              color: AppColors.primary,
                              size: 38,
                              iconSize: 18,
                            ),
                            const SizedBox(width: AppDimens.s12),
                            Expanded(
                              child: Text(
                                _selectedDeadline != null
                                    ? DateFormat(
                                        'dd MMMM yyyy',
                                        'id_ID',
                                      ).format(_selectedDeadline!)
                                    : 'Pilih Tanggal Target',
                                style: AppStyles.bodyMedium.copyWith(
                                  color: _selectedDeadline != null
                                      ? AppColors.textPrimary
                                      : AppColors.textMuted,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppDimens.lg),
                      FintechSectionHeader(
                        title: 'Kategori Tujuan Nabung',
                        actionLabel: 'Tambah',
                        onActionTap: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => const AddSavingsCategorySheet(),
                          );
                        },
                      ),
                      const SizedBox(height: AppDimens.sm),
                      BlocBuilder<SavingsCategoryBloc, SavingsCategoryState>(
                        builder: (context, state) {
                          if (state is SavingsCategoryLoaded) {
                            if (state.categories.isEmpty) {
                              return FintechCard(
                                radius: AppDimens.radiusM,
                                child: Text(
                                  'Belum ada kategori khusus (opsional). Ketuk "Tambah" untuk membuat kategori.',
                                  style: AppStyles.caption,
                                ),
                              );
                            }
                            final validIds = state.categories
                                .map((e) => e.id)
                                .toSet();
                            final dropdownValue =
                                validIds.contains(_selectedCategoryId)
                                ? _selectedCategoryId
                                : null;

                            return DropdownButtonFormField<String>(
                              value: dropdownValue,
                              dropdownColor: AppColors.surfaceElevated,
                              hint: Text(
                                'Pilih Kategori Tujuan (Opsional)',
                                style: AppStyles.bodyTextSecondary,
                              ),
                              isExpanded: true,
                              decoration: const InputDecoration(
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: AppDimens.md,
                                  vertical: AppDimens.s12,
                                ),
                              ),
                              items: state.categories.map((category) {
                                return DropdownMenuItem<String>(
                                  value: category.id,
                                  child: Row(
                                    children: [
                                      Icon(
                                        AppHelpers.getCategoryIcon(
                                          category.iconName,
                                        ),
                                        color: _parseColor(category.colorHex),
                                        size: 18,
                                      ),
                                      const SizedBox(width: AppDimens.sm),
                                      Text(
                                        category.name,
                                        style: AppStyles.bodyMedium,
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                              onChanged: (value) {
                                if (value == null) return;
                                final category = state.categories.firstWhere(
                                  (c) => c.id == value,
                                );
                                setState(() {
                                  _selectedCategoryId = value;
                                  _selectedCategoryName = category.name;
                                  _selectedCategoryIcon = category.iconName;
                                  _selectedCategoryColor = category.colorHex;
                                });
                              },
                            );
                          }
                          return FintechCard(
                            radius: AppDimens.radiusM,
                            child: Text(
                              'Memuat kategori...',
                              style: AppStyles.caption,
                            ),
                          );
                        },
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
                      text: isEdit ? 'Simpan Perubahan' : 'Simpan Target',
                      usePill: true,
                      height: AppDimens.buttonHeightL,
                      gradient: AppColors.primaryButtonGradient,
                      onPressed: _saveGoal,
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
}
