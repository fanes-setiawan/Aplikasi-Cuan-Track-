import 'package:cuan_track/features/category/domain/entities/category_entity.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_bloc.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_event.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_state.dart';
import 'package:cuan_track/features/payment_method/domain/entities/payment_method_entity.dart';
import 'package:cuan_track/features/payment_method/presentation/bloc/payment_method_bloc.dart';
import 'package:cuan_track/features/payment_method/presentation/bloc/payment_method_event.dart';
import 'package:cuan_track/features/payment_method/presentation/bloc/payment_method_state.dart';
import 'package:cuan_track/features/profile/presentation/pages/add_category_sheet.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/services/ad_service.dart';
import '../../../../core/services/audio_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/cuan_banner_ad_widget.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../../../injection_container.dart';
import '../../../home/domain/entities/transaction_entity.dart';
import '../../../home/presentation/bloc/home_bloc.dart';
import '../../../home/presentation/bloc/home_event.dart';
import '../bloc/add_transaction_bloc.dart';
import '../bloc/add_transaction_event.dart';
import '../bloc/add_transaction_state.dart';
import '../../../smart_capture/domain/services/temp_file_cleaner.dart';
import '../../../smart_capture/presentation/pages/receipt_camera_screen.dart';
import '../widgets/receipt_analysis_sheet.dart';

class AddTransactionScreen extends StatefulWidget {
  final bool isIncome;
  final TransactionEntity? transactionForEdit;
  final double? initialAmount;
  final String? initialNote;
  final String? initialTitle;
  final DateTime? initialDate;

  const AddTransactionScreen({
    super.key,
    this.isIncome = true,
    this.transactionForEdit,
    this.initialAmount,
    this.initialNote,
    this.initialTitle,
    this.initialDate,
  });

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  late bool _isIncome;
  String _rawAmount = "0";
  CategoryEntity? _selectedCategory;
  DateTime _selectedDate = DateTime.now();
  final TextEditingController _noteController = TextEditingController();
  PaymentMethodEntity? _selectedPaymentMethod;

  @override
  void initState() {
    super.initState();
    _isIncome = widget.transactionForEdit != null
        ? widget.transactionForEdit!.type == 'income'
        : widget.isIncome;

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      context.read<PaymentMethodBloc>().add(LoadPaymentMethods(user.uid));
      context.read<CategoryBloc>().add(LoadCategories(user.uid));
    }

    if (widget.transactionForEdit != null) {
      final t = widget.transactionForEdit!;
      _rawAmount = t.amount.toStringAsFixed(0);
      _selectedDate = t.date;
      _noteController.text = t.notes ?? '';
      if (t.categoryId.isNotEmpty && t.categoryName != null) {
        _selectedCategory = CategoryEntity(
          id: t.categoryId,
          userId: t.userId,
          name: t.categoryName!,
          iconName: 'category',
          colorHex: '#27AE60',
          type: t.type,
        );
      }
      if (t.paymentMethodId != null) {
        _selectedPaymentMethod = PaymentMethodEntity(
          id: t.paymentMethodId!,
          userId: t.userId,
          name: 'Loading...',
          type: 'Tunai',
          accountNumber: '',
          balance: 0.0,
          iconPath: '',
        );
      }
    } else {
      if (widget.initialAmount != null && widget.initialAmount! > 0) {
        _rawAmount = widget.initialAmount!.toStringAsFixed(0);
      }
      if (widget.initialNote != null) {
        _noteController.text = widget.initialNote!;
      }
      if (widget.initialDate != null) {
        _selectedDate = widget.initialDate!;
      }
    }
  }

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
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isLight = AppColors.isLight;
    final isEdit = widget.transactionForEdit != null;
    final accentColor = _isIncome ? AppColors.positive : AppColors.negative;

    return AppCanvasBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: Icon(Icons.close_rounded, color: AppColors.textPrimary),
            onPressed: () => Navigator.pop(context),
          ),
          centerTitle: true,
          title: Text(
            isEdit
                ? 'Edit Transaksi'
                : (_isIncome ? 'Tambah Pemasukan' : 'Tambah Pengeluaran'),
            style: AppStyles.heading3,
          ),
          actions: [
            if (!isEdit)
              Padding(
                padding: const EdgeInsets.only(right: AppDimens.sm),
                child: Center(
                  child: AppInteractiveScale(
                    enableHaptics: true,
                    onTap: _pickReceiptImage,
                    child: Tooltip(
                      message: 'Baca struk gambar dengan AI',
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceGlass,
                          shape: BoxShape.circle,
                          boxShadow: AppColors.cardShadow,
                        ),
                        child: Icon(
                          Icons.document_scanner_outlined,
                          color: AppColors.primary,
                          size: 19,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: BlocConsumer<AddTransactionBloc, AddTransactionState>(
          listener: (context, state) {
            if (state is AddTransactionSuccess) {
              if (_isIncome) {
                AudioService().playIncome();
              } else {
                AudioService().playExpense();
              }
              final user = FirebaseAuth.instance.currentUser;
              if (user != null) {
                context.read<HomeBloc>().add(LoadHomeData(user.uid));
              }
              sl<AdService>().showInterstitialAd();
              Navigator.pop(context);
            } else if (state is AddTransactionFailure) {
              AudioService().playError();
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(state.message)));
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
                        FintechSegmentedControl(
                          labels: const ['Pengeluaran', 'Pemasukan'],
                          selectedIndex: _isIncome ? 1 : 0,
                          onChanged: (idx) {
                            final nextIsIncome = idx == 1;
                            if (nextIsIncome != _isIncome) {
                              setState(() {
                                _isIncome = nextIsIncome;
                                _selectedCategory = null;
                              });
                            }
                          },
                        ),
                        const SizedBox(height: AppDimens.s20),
                        AppInteractiveScale(
                          onTap: _showNumericKeypadBottomSheet,
                          pressedScale: 0.985,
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
                                  'NOMINAL',
                                  style: AppStyles.caption.copyWith(
                                    letterSpacing: 1.4,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: AppDimens.sm),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: AppValueSwitcher(
                                    child: Row(
                                      key: ValueKey<String>(_formattedAmount),
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        Text(
                                          'Rp',
                                          style: AppStyles.figureLarge.copyWith(
                                            color: isLight
                                                ? AppColors.heroTextPrimary
                                                : accentColor,
                                          ),
                                        ),
                                        const SizedBox(width: AppDimens.sm),
                                        Text(
                                          _formattedAmount,
                                          style: AppStyles.figureHero.copyWith(
                                            color: isLight
                                                ? AppColors.heroTextPrimary
                                                : accentColor,
                                            fontSize: 40,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Container(
                                          width: 2.5,
                                          height: 32,
                                          margin: const EdgeInsets.only(
                                            left: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isLight
                                                ? AppColors.primary
                                                : accentColor,
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppDimens.sm),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.keyboard_outlined,
                                      size: 14,
                                      color: AppColors.textSecondary,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Ketuk untuk membuka keypad nominal',
                                      style: AppStyles.caption.copyWith(
                                        fontSize: 11.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppDimens.lg),
                        FintechSectionHeader(
                          title: 'Pilih Kategori',
                          actionLabel: 'Tambah',
                          onActionTap: _openAddCategorySheet,
                        ),
                        const SizedBox(height: AppDimens.s12),
                        BlocBuilder<CategoryBloc, CategoryState>(
                          builder: (context, catState) {
                            if (catState is CategoryLoading ||
                                catState is CategoryInitial) {
                              return Center(
                                child: Padding(
                                  padding: EdgeInsets.all(AppDimens.md),
                                  child: CircularProgressIndicator(
                                    color: AppColors.primary,
                                  ),
                                ),
                              );
                            } else if (catState is CategoryLoaded) {
                              final expectedType = _isIncome
                                  ? 'income'
                                  : 'expense';
                              final filteredCategories = catState.categories
                                  .where((c) => c.type == expectedType)
                                  .toList();

                              if (filteredCategories.isNotEmpty) {
                                if (_selectedCategory == null ||
                                    _selectedCategory!.type != expectedType) {
                                  _selectedCategory = filteredCategories.first;
                                }
                              }

                              return SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    ...filteredCategories.map(
                                      (cat) => _buildCategoryChip(cat),
                                    ),
                                    _buildAddCategoryButton(),
                                  ],
                                ),
                              );
                            }
                            return const SizedBox.shrink();
                          },
                        ),
                        const SizedBox(height: AppDimens.lg),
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
                              children: [
                                BlocBuilder<
                                  PaymentMethodBloc,
                                  PaymentMethodState
                                >(
                                  builder: (context, pmState) {
                                    String value = 'Loading...';
                                    if (pmState is PaymentMethodLoaded) {
                                      if (pmState.paymentMethods.isNotEmpty) {
                                        if (widget.transactionForEdit != null &&
                                            _selectedPaymentMethod != null) {
                                          _selectedPaymentMethod = pmState
                                              .paymentMethods
                                              .firstWhere(
                                                (method) =>
                                                    method.id ==
                                                    _selectedPaymentMethod!.id,
                                                orElse: () => pmState
                                                    .paymentMethods
                                                    .first,
                                              );
                                        } else {
                                          _selectedPaymentMethod ??=
                                              pmState.paymentMethods.first;
                                        }
                                        value = _selectedPaymentMethod!.name;
                                      } else {
                                        value = 'Belum ada metode';
                                      }
                                    } else if (pmState is PaymentMethodError) {
                                      value = 'Error';
                                    }

                                    return _buildInputRow(
                                      label: 'METODE PEMBAYARAN',
                                      value: value,
                                      icon:
                                          Icons.account_balance_wallet_outlined,
                                      onTap: () => _pickPaymentMethod(pmState),
                                    );
                                  },
                                ),
                                const FintechHairlineDivider(indent: 66),
                                _buildInputRow(
                                  label: 'TANGGAL',
                                  value: DateFormat(
                                    'EEEE, dd MMM yyyy',
                                    'id_ID',
                                  ).format(_selectedDate),
                                  icon: Icons.calendar_today_rounded,
                                  onTap: () async {
                                    final picked = await showDatePicker(
                                      context: context,
                                      initialDate: _selectedDate,
                                      firstDate: DateTime(2000),
                                      lastDate: DateTime(2100),
                                    );
                                    if (picked != null &&
                                        picked != _selectedDate) {
                                      setState(() {
                                        _selectedDate = picked;
                                      });
                                    }
                                  },
                                ),
                                const FintechHairlineDivider(indent: 66),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppDimens.md,
                                    vertical: AppDimens.sm,
                                  ),
                                  child: TextField(
                                    controller: _noteController,
                                    maxLines: 2,
                                    minLines: 1,
                                    cursorColor: AppColors.primary,
                                    decoration: InputDecoration(
                                      icon: FintechIconBadge(
                                        icon: Icons.notes_rounded,
                                        color: AppColors.primary,
                                        size: 38,
                                        iconSize: 18,
                                        isCircle: true,
                                      ),
                                      hintText:
                                          'Tambah catatan atau deskripsi...',
                                      hintStyle: AppStyles.bodyTextSecondary
                                          .copyWith(color: AppColors.textMuted),
                                      filled: false,
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                    ),
                                    style: AppStyles.bodyText,
                                  ),
                                ),
                              ],
                            ),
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
                      AppDimens.s12,
                    ),
                    child: state is AddTransactionLoading
                        ? SizedBox(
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
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  color: AppColors.onPrimary,
                                  strokeWidth: 2.5,
                                ),
                              ),
                            ),
                          )
                        : CustomButton(
                            text: isEdit
                                ? 'Simpan Perubahan'
                                : 'Simpan Transaksi',
                            usePill: true,
                            height: AppDimens.buttonHeightL,
                            gradient: AppColors.primaryButtonGradient,
                            onPressed: _saveTransaction,
                          ),
                  ),
                ),
                CuanBannerAdWidget(
                  adUnitId: AdService.transactionBannerAdUnitId,
                  showCloseButton: true,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _openAddCategorySheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          AddCategorySheet(initialType: _isIncome ? 'income' : 'expense'),
    );
  }

  Future<void> _pickPaymentMethod(PaymentMethodState state) async {
    if (state is! PaymentMethodLoaded || state.paymentMethods.isEmpty) return;

    final selected = await showModalBottomSheet<PaymentMethodEntity>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppDimens.radiusXL),
          ),
          border: Border(top: BorderSide(color: AppColors.hairline)),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: AppDimens.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: AppDimens.s12),
                Container(
                  height: 4,
                  width: 36,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: AppDimens.md),
                Text('Pilih Metode Pembayaran', style: AppStyles.heading3),
                const SizedBox(height: AppDimens.md),
                ...state.paymentMethods.map((m) {
                  final isCurrent = _selectedPaymentMethod?.id == m.id;
                  return ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppDimens.radiusM),
                    ),
                    leading: FintechIconBadge(
                      icon: m.type == 'Tunai'
                          ? Icons.payments_outlined
                          : Icons.account_balance_wallet_outlined,
                      color: isCurrent
                          ? AppColors.primary
                          : AppColors.textSecondary,
                      size: 40,
                      iconSize: 19,
                    ),
                    title: Text(m.name, style: AppStyles.bodyMedium),
                    subtitle: Text(m.type, style: AppStyles.caption),
                    trailing: isCurrent
                        ? Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.primary,
                            size: 20,
                          )
                        : null,
                    onTap: () => Navigator.pop(context, m),
                  );
                }),
                const SizedBox(height: AppDimens.md),
              ],
            ),
          ),
        ),
      ),
    );
    if (selected != null && mounted) {
      setState(() => _selectedPaymentMethod = selected);
    }
  }

  Widget _buildCategoryChip(CategoryEntity category) {
    final bool isSelected = _selectedCategory?.id == category.id;
    final bool isLight = AppColors.isLight;
    final Color activeForeground = isLight
        ? AppColors.primary
        : AppColors.emeraldBright;
    return GestureDetector(
      onTap: () => setState(() => _selectedCategory = category),
      child: AnimatedContainer(
        duration: AppDimens.durationFast,
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? (isLight ? AppColors.emeraldMuted : AppColors.emeraldTint)
              : AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(AppDimens.radiusPill),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.hairline,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              _getIconForName(category.iconName),
              size: 17,
              color: isSelected ? activeForeground : AppColors.textSecondary,
            ),
            const SizedBox(width: AppDimens.sm),
            Text(
              category.name,
              style: AppStyles.bodyText.copyWith(
                fontSize: 13,
                color: isSelected ? activeForeground : AppColors.textSecondary,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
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

  Widget _buildAddCategoryButton() {
    return GestureDetector(
      onTap: _openAddCategorySheet,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.hairline),
        ),
        child: Icon(Icons.add_rounded, color: AppColors.primary, size: 20),
      ),
    );
  }

  Widget _buildInputRow({
    required String label,
    required String value,
    required IconData icon,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppDimens.md),
          child: Row(
            children: [
              FintechIconBadge(
                icon: icon,
                color: AppColors.primary,
                size: 38,
                iconSize: 18,
                isCircle: true,
              ),
              const SizedBox(width: AppDimens.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppStyles.caption.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: AppStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
                size: 20,
              ),
            ],
          ),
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
                          color: _isIncome
                              ? AppColors.positive
                              : AppColors.textPrimary,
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
          setModalState(() {
            _updateAmount(key);
          });
          setState(() {});
        },
        child: Container(
          height: 60,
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

  Future<void> _pickReceiptImage() async {
    final path = await ReceiptCameraScreen.open(context);
    if (path != null && path.isNotEmpty && mounted) {
      try {
        await ReceiptAnalysisSheet.show(context, path);
      } finally {
        await TempFileCleaner.deleteIfManaged(path);
      }
    }
  }

  void _saveTransaction() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final amountParsed = double.tryParse(_rawAmount) ?? 0.0;

    if (amountParsed <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Nominal tidak boleh nol.")));
      return;
    }

    final resolvedTitle =
        (widget.initialTitle != null && widget.initialTitle!.trim().isNotEmpty)
        ? widget.initialTitle!.trim()
        : (widget.transactionForEdit != null &&
                  widget.transactionForEdit!.title.trim().isNotEmpty
              ? widget.transactionForEdit!.title.trim()
              : (_isIncome ? "Pemasukan" : "Pengeluaran"));

    final entity = TransactionEntity(
      id: widget.transactionForEdit?.id ?? '',
      userId: user.uid,
      title: resolvedTitle,
      amount: amountParsed,
      type: _isIncome ? 'income' : 'expense',
      categoryId: _selectedCategory?.id ?? '',
      categoryName: _selectedCategory?.name ?? '',
      paymentMethodId: _selectedPaymentMethod?.id,
      date: _selectedDate,
      notes: _noteController.text.trim(),
    );

    if (widget.transactionForEdit != null) {
      context.read<AddTransactionBloc>().add(UpdateTransaction(entity));
    } else {
      context.read<AddTransactionBloc>().add(SubmitTransaction(entity));
    }
  }
}
