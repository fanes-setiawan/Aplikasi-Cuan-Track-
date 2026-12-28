import 'package:cuan_track/features/category/domain/entities/category_entity.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_bloc.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_event.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_state.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../domain/entities/budget_entity.dart';
import '../bloc/edit_budget_bloc.dart';
import '../bloc/edit_budget_event.dart';
import '../bloc/edit_budget_state.dart';

class EditBudgetScreen extends StatefulWidget {
  final BudgetEntity budget;
  final bool autoLoad;
  final String? userIdOverride;

  const EditBudgetScreen({
    super.key,
    required this.budget,
    this.autoLoad = true,
    this.userIdOverride,
  });

  @override
  State<EditBudgetScreen> createState() => _EditBudgetScreenState();
}

class _EditBudgetScreenState extends State<EditBudgetScreen> {
  static const List<String> _periods = ['Mingguan', 'Bulanan', 'Tahunan'];

  late String _selectedPeriod;
  late bool _remindMe;
  CategoryEntity? _selectedCategory;
  late String _rawAmount;

  String get _formattedAmount {
    if (_rawAmount.isEmpty) return "0";
    final amountParsed = double.tryParse(_rawAmount) ?? 0.0;
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: '',
      decimalDigits: 0,
    ).format(amountParsed).trim();
  }

  @override
  void initState() {
    super.initState();
    _selectedPeriod = _periods.contains(widget.budget.period)
        ? widget.budget.period
        : 'Bulanan';
    _remindMe = widget.budget.remindMe;

    if (widget.budget.amount == widget.budget.amount.toInt()) {
      _rawAmount = widget.budget.amount.toInt().toString();
    } else {
      _rawAmount = widget.budget.amount.toString();
    }

    if (widget.autoLoad) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        context.read<CategoryBloc>().add(LoadCategories(user.uid));
      }
    }
  }

  CategoryEntity? _resolveCategory(List<CategoryEntity> expenseCategories) {
    if (_selectedCategory != null) return _selectedCategory;
    if (expenseCategories.isEmpty) return null;
    for (final c in expenseCategories) {
      if (c.name == widget.budget.categoryName) return c;
    }
    return expenseCategories.first;
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isLight = AppColors.isLight;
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
          title: Text('Edit Anggaran', style: AppStyles.heading3),
        ),
        body: BlocConsumer<EditBudgetBloc, EditBudgetState>(
          listener: (context, state) {
            if (state is EditBudgetSuccess) {
              AppHelpers.showSnackBar(context, 'Anggaran berhasil diperbarui!');
              Navigator.pop(context);
            } else if (state is EditBudgetError) {
              AppHelpers.showSnackBar(
                context,
                'Gagal: ${state.message}',
                isError: true,
              );
            }
          },
          builder: (context, state) {
            return Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      AppDimens.screenHorizontal,
                      AppDimens.sm,
                      AppDimens.screenHorizontal,
                      AppDimens.lg,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: _showNumericKeypadBottomSheet,
                          child: FintechHeroCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppDimens.s20,
                              vertical: AppDimens.lg,
                            ),
                            gradient: isLight
                                ? AppColors.heroBalanceGradient
                                : AppColors.cardTonalGradient,
                            child: Column(
                              children: [
                                Text(
                                  'BATAS ANGGARAN',
                                  style: AppStyles.caption.copyWith(
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.3,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: AppDimens.sm),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(
                                        'Rp',
                                        style: AppStyles.figureLarge.copyWith(
                                          color: isLight
                                              ? AppColors.heroTextPrimary
                                              : AppColors.primary,
                                        ),
                                      ),
                                      const SizedBox(width: AppDimens.sm),
                                      Text(
                                        _formattedAmount,
                                        style: AppStyles.figureHero.copyWith(
                                          color: isLight
                                              ? AppColors.heroTextPrimary
                                              : AppColors.primary,
                                          fontSize: 40,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppDimens.sm),
                                Text(
                                  'Ketuk untuk mengubah nominal',
                                  style: AppStyles.caption.copyWith(
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppDimens.lg),
                        Text(
                          'KATEGORI',
                          style: AppStyles.caption.copyWith(
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: AppDimens.sm),
                        BlocBuilder<CategoryBloc, CategoryState>(
                          builder: (context, catState) {
                            if (catState is CategoryLoading ||
                                catState is CategoryInitial) {
                              return FintechCard(
                                radius: AppDimens.radiusM,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: AppColors.primary,
                                  ),
                                ),
                              );
                            } else if (catState is CategoryLoaded) {
                              final expenseCategories = catState.categories
                                  .where((c) => c.type == 'expense')
                                  .toList();

                              if (expenseCategories.isEmpty) {
                                return FintechCard(
                                  radius: AppDimens.radiusM,
                                  child: Text(
                                    widget.budget.categoryName,
                                    style: AppStyles.bodyMedium,
                                  ),
                                );
                              }

                              final activeCategory = _resolveCategory(
                                expenseCategories,
                              );
                              _selectedCategory = activeCategory;

                              return FintechCard(
                                radius: AppDimens.radiusM,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppDimens.md,
                                  vertical: 4,
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<CategoryEntity>(
                                    value: activeCategory,
                                    dropdownColor: AppColors.surfaceElevated,
                                    isExpanded: true,
                                    icon: Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      color: AppColors.textSecondary,
                                    ),
                                    items: expenseCategories.map((cat) {
                                      return DropdownMenuItem<CategoryEntity>(
                                        value: cat,
                                        child: Row(
                                          children: [
                                            Icon(
                                              _getIconForName(cat.iconName),
                                              color: AppColors.primary,
                                              size: 20,
                                            ),
                                            const SizedBox(
                                              width: AppDimens.s12,
                                            ),
                                            Text(
                                              cat.name,
                                              style: AppStyles.bodyMedium,
                                            ),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(() => _selectedCategory = val);
                                      }
                                    },
                                  ),
                                ),
                              );
                            }
                            return const SizedBox.shrink();
                          },
                        ),
                        const SizedBox(height: AppDimens.lg),
                        Text(
                          'PERIODE',
                          style: AppStyles.caption.copyWith(
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: AppDimens.sm),
                        FintechSegmentedControl(
                          labels: _periods,
                          selectedIndex: _periods.indexOf(_selectedPeriod),
                          onChanged: (idx) {
                            setState(() => _selectedPeriod = _periods[idx]);
                          },
                        ),
                        const SizedBox(height: AppDimens.lg),
                        FintechCard(
                          radius: AppDimens.radiusL,
                          child: Row(
                            children: [
                              FintechIconBadge(
                                icon: Icons.notifications_active_outlined,
                                color: AppColors.primary,
                                size: 40,
                                iconSize: 20,
                              ),
                              const SizedBox(width: AppDimens.s12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Ingatkan Saya',
                                      style: AppStyles.bodyMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Beritahu saat mencapai 80% limit',
                                      style: AppStyles.caption,
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: _remindMe,
                                onChanged: (val) =>
                                    setState(() => _remindMe = val),
                                activeThumbColor: AppColors.onPrimary,
                                activeTrackColor: AppColors.primary,
                              ),
                            ],
                          ),
                        ),
                      ],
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
                        if (state is EditBudgetLoading)
                          SizedBox(
                            width: double.infinity,
                            height: AppDimens.buttonHeightL,
                            child: ElevatedButton(
                              onPressed: null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary.withValues(
                                  alpha: 0.6,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppDimens.radiusPill,
                                  ),
                                ),
                              ),
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  color: AppColors.onPrimary,
                                  strokeWidth: 2.5,
                                ),
                              ),
                            ),
                          )
                        else
                          CustomButton(
                            text: 'Simpan Perubahan',
                            usePill: true,
                            height: AppDimens.buttonHeightL,
                            gradient: AppColors.primaryButtonGradient,
                            onPressed: _saveBudget,
                          ),
                        const SizedBox(height: AppDimens.sm),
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
            );
          },
        ),
      ),
    );
  }

  void _showNumericKeypadBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimens.radiusXL),
        ),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: AppDimens.s12),
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimens.md,
                      vertical: AppDimens.sm,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const SizedBox(width: 48),
                        Text('Masukkan Nominal', style: AppStyles.heading3),
                        IconButton(
                          icon: Icon(
                            Icons.check_rounded,
                            color: AppColors.primary,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimens.lg,
                      vertical: AppDimens.md,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Rp $_formattedAmount',
                        style: AppStyles.figureHero.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                  _buildKeyboardRow(['1', '2', '3'], setModalState),
                  _buildKeyboardRow(['4', '5', '6'], setModalState),
                  _buildKeyboardRow(['7', '8', '9'], setModalState),
                  _buildKeyboardRow(['000', '0', 'DEL'], setModalState),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildKeyboardRow(List<String> keys, StateSetter setModalState) {
    return Row(
      children: keys.map((key) => _buildKey(key, setModalState)).toList(),
    );
  }

  Widget _buildKey(String key, StateSetter setModalState) {
    return Expanded(
      child: InkWell(
        onTap: () {
          setModalState(() => _updateAmount(key));
          setState(() {});
        },
        child: Container(
          height: 58,
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.hairline, width: 0.5),
          ),
          child: Center(
            child: key == 'DEL'
                ? Icon(
                    Icons.backspace_outlined,
                    color: AppColors.textSecondary,
                    size: 20,
                  )
                : Text(
                    key,
                    style: AppStyles.figureLarge.copyWith(
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  void _updateAmount(String key) {
    if (key == 'DEL') {
      if (_rawAmount.length > 1) {
        _rawAmount = _rawAmount.substring(0, _rawAmount.length - 1);
      } else {
        _rawAmount = "0";
      }
    } else {
      if (_rawAmount == "0") {
        if (key != '000' && key != '0') {
          _rawAmount = key;
        }
      } else {
        if (_rawAmount.length < 12) {
          _rawAmount += key;
          if (_rawAmount.length > 12) {
            _rawAmount = _rawAmount.substring(0, 12);
          }
        }
      }
    }
  }

  IconData _getIconForName(String name) {
    if (name.contains('salary')) return Icons.payments_outlined;
    if (name.contains('business')) return Icons.business_center_outlined;
    if (name.contains('bonus')) return Icons.stars_outlined;
    if (name.contains('invest')) return Icons.show_chart_outlined;
    if (name.contains('food')) return Icons.fastfood_outlined;
    if (name.contains('transport')) return Icons.directions_car_outlined;
    if (name.contains('shopping')) return Icons.shopping_bag_outlined;
    if (name.contains('entertainment')) return Icons.sports_esports_outlined;
    if (name.contains('home')) return Icons.home_outlined;
    if (name.contains('heart')) return Icons.favorite_border_outlined;
    if (name.contains('cafe')) return Icons.local_cafe_outlined;
    if (name.contains('travel')) return Icons.flight_takeoff_outlined;
    if (name.contains('education')) return Icons.school_outlined;
    return Icons.category_outlined;
  }

  void _saveBudget() {
    final amount = double.tryParse(_rawAmount) ?? 0;
    if (amount <= 0) {
      AppHelpers.showSnackBar(
        context,
        'Nominal tidak boleh kosong',
        isError: true,
      );
      return;
    }

    final userId =
        widget.userIdOverride ?? FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;

    final updatedBudget = BudgetEntity(
      id: widget.budget.id,
      userId: widget.budget.userId,
      categoryName: _selectedCategory?.name ?? widget.budget.categoryName,
      amount: amount,
      period: _selectedPeriod.isEmpty ? widget.budget.period : _selectedPeriod,
      remindMe: _remindMe,
      createdAt: widget.budget.createdAt,
    );

    context.read<EditBudgetBloc>().add(UpdateBudgetEvent(updatedBudget));
  }
}
