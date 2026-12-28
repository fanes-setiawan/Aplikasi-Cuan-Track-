import 'package:cuan_track/features/category/domain/entities/category_entity.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_bloc.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_event.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_state.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/services/audio_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../domain/entities/budget_entity.dart';
import '../bloc/add_budget_bloc.dart';
import '../bloc/add_budget_event.dart';
import '../bloc/add_budget_state.dart';

class AddBudgetScreen extends StatefulWidget {
  final bool autoLoad;
  final String? userIdOverride;

  const AddBudgetScreen({super.key, this.autoLoad = true, this.userIdOverride});

  @override
  State<AddBudgetScreen> createState() => _AddBudgetScreenState();
}

class _AddBudgetScreenState extends State<AddBudgetScreen> {
  static const List<String> _periods = ['Mingguan', 'Bulanan', 'Tahunan'];

  String _selectedPeriod = 'Bulanan';
  bool _remindMe = true;
  CategoryEntity? _selectedCategory;
  String _rawAmount = "0";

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
    if (widget.autoLoad) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        context.read<CategoryBloc>().add(LoadCategories(user.uid));
      }
    }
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
          title: Text('Tambah Anggaran', style: AppStyles.heading3),
        ),
        body: BlocConsumer<AddBudgetBloc, AddBudgetState>(
          listener: (context, state) {
            if (state is AddBudgetSuccess) {
              AudioService().playSuccess();
              AppHelpers.showSnackBar(context, 'Anggaran berhasil disimpan!');
              Navigator.pop(context);
            } else if (state is AddBudgetError) {
              AudioService().playError();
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
                        FintechHeroCard(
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
                                'LIMIT ANGGARAN',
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
                                    Container(
                                      width: 2.5,
                                      height: 32,
                                      margin: const EdgeInsets.only(left: 5),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppDimens.lg),
                        Text(
                          'PILIH KATEGORI',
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
                              return Center(
                                child: Padding(
                                  padding: EdgeInsets.all(AppDimens.sm),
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
                                    'Belum ada kategori pengeluaran',
                                    style: AppStyles.bodyTextSecondary,
                                  ),
                                );
                              }
                              _selectedCategory ??= expenseCategories.first;

                              return FintechCard(
                                radius: AppDimens.radiusM,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppDimens.md,
                                  vertical: 4,
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<CategoryEntity>(
                                    value: _selectedCategory,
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
                                      'Notifikasi saat mencapai 80% limit',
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
                if (MediaQuery.of(context).viewInsets.bottom == 0)
                  _buildNumericKeypad(),
              ],
            );
          },
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimens.screenHorizontal,
              AppDimens.sm,
              AppDimens.screenHorizontal,
              AppDimens.md,
            ),
            child: BlocBuilder<AddBudgetBloc, AddBudgetState>(
              builder: (context, state) {
                if (state is AddBudgetLoading) {
                  return SizedBox(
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
                  );
                }
                return CustomButton(
                  text: 'Simpan Anggaran',
                  usePill: true,
                  height: AppDimens.buttonHeightL,
                  gradient: AppColors.primaryButtonGradient,
                  onPressed: _saveBudget,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNumericKeypad() {
    return Container(
      color: AppColors.surfaceDeep,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildKeyboardRow(['1', '2', '3']),
          _buildKeyboardRow(['4', '5', '6']),
          _buildKeyboardRow(['7', '8', '9']),
          _buildKeyboardRow(['000', '0', 'DEL']),
        ],
      ),
    );
  }

  Widget _buildKeyboardRow(List<String> keys) {
    return Row(children: keys.map((key) => _buildKey(key)).toList());
  }

  Widget _buildKey(String key) {
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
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
          });
        },
        child: Container(
          height: 54,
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
        'Nominal anggaran tidak boleh nol',
        isError: true,
      );
      return;
    }

    final userId =
        widget.userIdOverride ?? FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;

    final budget = BudgetEntity(
      id: '',
      userId: userId,
      categoryName: _selectedCategory?.name ?? 'Uncategorized',
      amount: amount,
      period: _selectedPeriod,
      remindMe: _remindMe,
      createdAt: DateTime.now(),
    );

    context.read<AddBudgetBloc>().add(SaveBudgetEvent(budget));
  }
}
