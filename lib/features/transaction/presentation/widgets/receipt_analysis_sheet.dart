import 'dart:io';
import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/services/audio_service.dart';
import '../../../../core/services/receipt_analyzer_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../../category/domain/entities/category_entity.dart';
import '../../../category/presentation/bloc/category_bloc.dart';
import '../../../category/presentation/bloc/category_event.dart';
import '../../../category/presentation/bloc/category_state.dart';
import '../../../home/domain/entities/transaction_entity.dart';
import '../../../home/presentation/bloc/home_bloc.dart';
import '../../../home/presentation/bloc/home_event.dart';
import '../../../payment_method/domain/entities/payment_method_entity.dart';
import '../../../payment_method/presentation/bloc/payment_method_bloc.dart';
import '../../../payment_method/presentation/bloc/payment_method_event.dart';
import '../../../payment_method/presentation/bloc/payment_method_state.dart';
import '../bloc/add_transaction_bloc.dart';
import '../bloc/add_transaction_event.dart';
import '../bloc/add_transaction_state.dart';
import '../pages/add_transaction_screen.dart';

class ReceiptAnalysisSheet extends StatefulWidget {
  final String imagePath;
  final ReceiptAnalyzerService? analyzerOverride;
  final bool autoLoad;
  final String? userIdOverride;

  const ReceiptAnalysisSheet({
    super.key,
    required this.imagePath,
    this.analyzerOverride,
    this.autoLoad = true,
    this.userIdOverride,
  });

  static Future<void> show(BuildContext context, String imagePath) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimens.radiusXL),
        ),
      ),
      builder: (_) => ReceiptAnalysisSheet(imagePath: imagePath),
    );
  }

  @override
  State<ReceiptAnalysisSheet> createState() => _ReceiptAnalysisSheetState();
}

class _ReceiptAnalysisSheetState extends State<ReceiptAnalysisSheet> {
  late final ReceiptAnalyzerService _analyzer;
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  bool _isAnalyzing = true;
  bool _isSaving = false;
  String? _errorMessage;
  ReceiptAnalysisResult? _result;

  bool _isIncome = false;
  DateTime _selectedDate = DateTime.now();
  CategoryEntity? _selectedCategory;
  PaymentMethodEntity? _selectedPaymentMethod;

  @override
  void initState() {
    super.initState();
    _analyzer = widget.analyzerOverride ?? ReceiptAnalyzerService();
    if (widget.autoLoad) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        context.read<CategoryBloc>().add(LoadCategories(user.uid));
        context.read<PaymentMethodBloc>().add(LoadPaymentMethods(user.uid));
      }
    }
    _runAnalysis();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _titleController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _runAnalysis() async {
    setState(() {
      _isAnalyzing = true;
      _errorMessage = null;
    });

    try {
      final catState = context.read<CategoryBloc>().state;
      final pmState = context.read<PaymentMethodBloc>().state;

      final incomeCats = <String>[];
      final expenseCats = <String>[];
      if (catState is CategoryLoaded) {
        for (final c in catState.categories) {
          if (c.type == 'income') {
            incomeCats.add(c.name);
          } else {
            expenseCats.add(c.name);
          }
        }
      }

      final methodNames = <String>[];
      if (pmState is PaymentMethodLoaded) {
        for (final m in pmState.paymentMethods) {
          methodNames.add(m.name);
        }
      }

      final result = await _analyzer.analyzeReceiptImage(
        imagePath: widget.imagePath,
        availableIncomeCategories: incomeCats,
        availableExpenseCategories: expenseCats,
        availablePaymentMethods: methodNames,
      );

      if (!mounted) return;

      _isIncome = result.isIncome;
      _selectedDate = result.date;
      _titleController.text = result.title.isNotEmpty
          ? result.title
          : (_isIncome ? 'Pemasukan' : 'Pengeluaran');
      _noteController.text = result.notes;
      if (result.amount > 0) {
        _amountController.text = NumberFormat.decimalPattern(
          'id_ID',
        ).format(result.amount.round());
      } else {
        _amountController.clear();
      }

      _matchCategoryAndMethod(result);

      setState(() {
        _result = result;
        _isAnalyzing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isAnalyzing = false;
      });
    }
  }

  void _matchCategoryAndMethod(ReceiptAnalysisResult result) {
    final catState = context.read<CategoryBloc>().state;
    if (catState is CategoryLoaded) {
      final targetType = _isIncome ? 'income' : 'expense';
      final candidates = catState.categories
          .where((c) => c.type == targetType)
          .toList();
      if (candidates.isNotEmpty) {
        final suggestion = result.categorySuggestion.toLowerCase();
        _selectedCategory = candidates.firstWhere(
          (c) =>
              c.name.toLowerCase() == suggestion ||
              (suggestion.isNotEmpty &&
                  (c.name.toLowerCase().contains(suggestion) ||
                      suggestion.contains(c.name.toLowerCase()))),
          orElse: () => candidates.first,
        );
      }
    }

    final pmState = context.read<PaymentMethodBloc>().state;
    if (pmState is PaymentMethodLoaded && pmState.paymentMethods.isNotEmpty) {
      final suggestion = result.paymentMethodSuggestion.toLowerCase();
      if (suggestion.isNotEmpty) {
        try {
          _selectedPaymentMethod = pmState.paymentMethods.firstWhere(
            (m) =>
                m.name.toLowerCase() == suggestion ||
                m.name.toLowerCase().contains(suggestion) ||
                suggestion.contains(m.name.toLowerCase()),
          );
        } catch (_) {
          _selectedPaymentMethod = pmState.paymentMethods.first;
        }
      } else {
        _selectedPaymentMethod = pmState.paymentMethods.first;
      }
    }
  }

  double _parsedAmount() {
    final cleaned = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    return double.tryParse(cleaned) ?? 0.0;
  }

  void _saveDirect() {
    final userId =
        widget.userIdOverride ?? FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) {
      AppHelpers.showSnackBar(
        context,
        'Silakan masuk terlebih dahulu',
        isError: true,
      );
      return;
    }

    final amount = _parsedAmount();
    if (amount <= 0) {
      AppHelpers.showSnackBar(
        context,
        'Nominal harus lebih dari 0',
        isError: true,
      );
      return;
    }

    setState(() => _isSaving = true);

    final entity = TransactionEntity(
      id: '',
      userId: userId,
      title: _titleController.text.trim().isNotEmpty
          ? _titleController.text.trim()
          : (_isIncome ? 'Pemasukan' : 'Pengeluaran'),
      amount: amount,
      type: _isIncome ? 'income' : 'expense',
      categoryId: _selectedCategory?.id ?? '',
      categoryName: _selectedCategory?.name ?? 'Lainnya',
      paymentMethodId: _selectedPaymentMethod?.id,
      date: _selectedDate,
      notes: _noteController.text.trim(),
    );

    context.read<AddTransactionBloc>().add(SubmitTransaction(entity));
  }

  void _openFullForm() {
    final amount = _parsedAmount();
    final title = _titleController.text.trim();
    final note = _noteController.text.trim();
    final isIncome = _isIncome;
    final date = _selectedDate;

    Navigator.pop(context);
    Navigator.push(
      context,
      AppMotion.route(
        AddTransactionScreen(
          isIncome: isIncome,
          initialAmount: amount > 0 ? amount : null,
          initialTitle: title.isNotEmpty ? title : null,
          initialNote: note.isNotEmpty ? note : null,
          initialDate: date,
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _selectedDate.hour,
          _selectedDate.minute,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final bottomInset = mediaQuery.viewInsets.bottom;
    final bottomSafePadding = mediaQuery.viewPadding.bottom;
    final bottomPadding =
        math.max(bottomInset, bottomSafePadding) + AppDimens.lg;
    final bool isLowConfidence =
        _result != null &&
        (!_result!.isReceipt ||
            _result!.confidence.toLowerCase() == 'low' ||
            _result!.amount <= 0 ||
            _result!.title.trim().isEmpty);

    return BlocListener<AddTransactionBloc, AddTransactionState>(
      listener: (context, state) {
        if (!_isSaving) return;
        if (state is AddTransactionSuccess) {
          setState(() => _isSaving = false);
          if (_isIncome) {
            AudioService().playIncome();
          } else {
            AudioService().playExpense();
          }
          final userId =
              widget.userIdOverride ?? FirebaseAuth.instance.currentUser?.uid;
          if (userId != null) {
            try {
              context.read<HomeBloc>().add(LoadHomeData(userId));
            } catch (_) {}
          }
          Navigator.pop(context);
          AppHelpers.showSnackBar(context, 'Transaksi dari struk tersimpan');
        } else if (state is AddTransactionFailure) {
          setState(() => _isSaving = false);
          AudioService().playError();
          AppHelpers.showSnackBar(context, state.message, isError: true);
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppDimens.radiusXL),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppDimens.screenHorizontal,
            AppDimens.s12,
            AppDimens.screenHorizontal,
            bottomPadding,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: AppDimens.md),
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppDimens.radiusM),
                      child: widget.imagePath.toLowerCase().endsWith('.pdf')
                          ? FintechIconBadge(
                              key: const Key('receipt_pdf_preview_badge'),
                              icon: Icons.picture_as_pdf_rounded,
                              color: AppColors.primary,
                              size: 52,
                              iconSize: 26,
                            )
                          : Image.file(
                              File(widget.imagePath),
                              width: 52,
                              height: 52,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => FintechIconBadge(
                                icon: Icons.receipt_long_rounded,
                                color: AppColors.primary,
                                size: 52,
                                iconSize: 24,
                              ),
                            ),
                    ),
                    const SizedBox(width: AppDimens.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  'Scan Struk AI',
                                  style: AppStyles.heading3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: AppDimens.sm),
                              if (_isAnalyzing)
                                FintechStatusBadge(
                                  label: 'Memindai',
                                  color: AppColors.info,
                                )
                              else if (_errorMessage != null)
                                FintechStatusBadge(
                                  label: 'Gagal',
                                  color: AppColors.negative,
                                )
                              else if (isLowConfidence)
                                FintechStatusBadge(
                                  label: 'Perlu Periksa',
                                  color: AppColors.warning,
                                )
                              else
                                FintechStatusBadge(
                                  label: 'Terdeteksi',
                                  color: AppColors.positive,
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _isAnalyzing
                                ? 'Membaca detail transaksi dari gambar...'
                                : (_errorMessage != null
                                      ? 'Gagal membaca gambar struk'
                                      : 'Periksa & koreksi hasil sebelum menyimpan'),
                            style: AppStyles.caption,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(
                        Icons.close_rounded,
                        color: AppColors.textMuted,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppDimens.md),
                Divider(height: 1, color: AppColors.hairline),
                const SizedBox(height: AppDimens.md),
                if (_isAnalyzing)
                  _buildLoadingBody()
                else if (_errorMessage != null)
                  _buildErrorBody()
                else
                  _buildResultBody(isLowConfidence: isLowConfidence),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingBody() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppDimens.xl),
      child: Center(
        child: Column(
          children: [
            SizedBox(
              width: 30,
              height: 30,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: AppDimens.md),
            Text(
              'Mendeteksi nominal, merchant, dan jenis transaksi...',
              style: AppStyles.bodyTextSecondary,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FintechCard(
          color: AppColors.negativeTint,
          borderColor: AppColors.negative.withValues(alpha: 0.4),
          padding: const EdgeInsets.all(AppDimens.md),
          child: Row(
            children: [
              Icon(
                Icons.error_outline_rounded,
                color: AppColors.negative,
                size: 20,
              ),
              const SizedBox(width: AppDimens.s12),
              Expanded(
                child: Text(
                  _errorMessage ?? 'Terjadi kesalahan saat membaca struk',
                  style: AppStyles.bodyText.copyWith(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppDimens.md),
        Row(
          children: [
            Expanded(
              child: CustomButton(
                text: 'Coba Lagi',
                isOutlined: true,
                onPressed: _runAnalysis,
              ),
            ),
            const SizedBox(width: AppDimens.s12),
            Expanded(
              child: CustomButton(
                text: 'Catat Manual',
                gradient: AppColors.primaryButtonGradient,
                onPressed: _openFullForm,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildResultBody({required bool isLowConfidence}) {
    final result = _result!;
    final dateStr = DateFormat(
      'dd MMM yyyy · HH:mm',
      'id_ID',
    ).format(_selectedDate);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isLowConfidence) ...[
          FintechCard(
            color: AppColors.warningTint,
            borderColor: AppColors.warning.withValues(alpha: 0.45),
            padding: const EdgeInsets.all(AppDimens.s12),
            radius: AppDimens.radiusM,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.warning,
                  size: 18,
                ),
                const SizedBox(width: AppDimens.sm),
                Expanded(
                  child: Text(
                    !result.isReceipt
                        ? 'Gambar ini mungkin bukan struk transaksi. Periksa ulang seluruh detail sebelum menyimpan.'
                        : 'Sebagian data struk belum terbaca lengkap. Mohon lengkapi atau koreksi nominal & merchant.',
                    style: AppStyles.caption.copyWith(
                      color: AppColors.textPrimary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimens.md),
        ],
        FintechSegmentedControl(
          labels: const ['Pengeluaran', 'Pemasukan'],
          selectedIndex: _isIncome ? 1 : 0,
          onChanged: (idx) {
            final nextIsIncome = idx == 1;
            if (nextIsIncome != _isIncome) {
              setState(() {
                _isIncome = nextIsIncome;
                _selectedCategory = null;
                _matchCategoryAndMethod(result);
              });
            }
          },
        ),
        const SizedBox(height: AppDimens.md),
        Text(
          'TOTAL NOMINAL',
          style: AppStyles.caption.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _amountController,
          keyboardType: TextInputType.number,
          inputFormatters: [CurrencyFormatter()],
          style: AppStyles.figureLarge.copyWith(
            color: _isIncome ? AppColors.positive : AppColors.textPrimary,
          ),
          decoration: InputDecoration(
            prefixText: 'Rp ',
            prefixStyle: AppStyles.figureLarge.copyWith(
              color: AppColors.textMuted,
            ),
            hintText: '0',
          ),
        ),
        const SizedBox(height: AppDimens.s12),
        Text(
          'MERCHANT / JUDUL TRANSAKSI',
          style: AppStyles.caption.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _titleController,
          style: AppStyles.bodyText,
          decoration: const InputDecoration(
            hintText: 'Contoh: Transfer SeaBank, Indomaret',
          ),
        ),
        const SizedBox(height: AppDimens.s12),
        BlocBuilder<CategoryBloc, CategoryState>(
          builder: (context, state) {
            if (state is! CategoryLoaded) return const SizedBox.shrink();
            final targetType = _isIncome ? 'income' : 'expense';
            final cats = state.categories
                .where((c) => c.type == targetType)
                .toList();
            if (cats.isEmpty) return const SizedBox.shrink();
            _selectedCategory ??= cats.first;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'KATEGORI',
                  style: AppStyles.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: AppDimens.sm),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: cats.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: AppDimens.sm),
                    itemBuilder: (_, index) {
                      final cat = cats[index];
                      return FintechFilterChip(
                        label: cat.name,
                        selected: _selectedCategory?.id == cat.id,
                        onTap: () => setState(() => _selectedCategory = cat),
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppDimens.s12),
              ],
            );
          },
        ),
        BlocBuilder<PaymentMethodBloc, PaymentMethodState>(
          builder: (context, state) {
            if (state is PaymentMethodLoaded &&
                state.paymentMethods.isNotEmpty) {
              _selectedPaymentMethod ??= state.paymentMethods.first;
            }
            return FintechCard(
              color: AppColors.surfaceElevated,
              radius: AppDimens.radiusM,
              padding: const EdgeInsets.all(AppDimens.s12),
              child: Column(
                children: [
                  InkWell(
                    onTap: _pickDate,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.calendar_today_rounded,
                              size: 15,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: AppDimens.sm),
                            Text('Tanggal & Waktu', style: AppStyles.caption),
                          ],
                        ),
                        Text(
                          dateStr,
                          style: AppStyles.metaMono.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (result.paymentMethodSuggestion.isNotEmpty ||
                      _selectedPaymentMethod != null) ...[
                    Divider(height: AppDimens.md, color: AppColors.hairline),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.account_balance_wallet_outlined,
                              size: 15,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: AppDimens.sm),
                            Text('Sumber Dana', style: AppStyles.caption),
                          ],
                        ),
                        Text(
                          _selectedPaymentMethod?.name ??
                              result.paymentMethodSuggestion,
                          style: AppStyles.metaMono.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          },
        ),
        const SizedBox(height: AppDimens.s12),
        Text(
          'CATATAN / RINGKASAN ITEM',
          style: AppStyles.caption.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _noteController,
          style: AppStyles.bodyText,
          maxLines: 2,
          decoration: const InputDecoration(hintText: 'Catatan tambahan...'),
        ),
        const SizedBox(height: AppDimens.lg),
        if (_isSaving)
          SizedBox(
            width: double.infinity,
            height: AppDimens.buttonHeightL,
            child: ElevatedButton(
              onPressed: null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary.withValues(alpha: 0.6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                ),
              ),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: AppColors.onPrimary,
                ),
              ),
            ),
          )
        else
          CustomButton(
            text: 'Simpan Transaksi',
            usePill: true,
            height: AppDimens.buttonHeightL,
            gradient: AppColors.primaryButtonGradient,
            onPressed: _saveDirect,
          ),
        const SizedBox(height: AppDimens.sm),
        Row(
          children: [
            Expanded(
              child: TextButton(
                onPressed: _isSaving ? null : _openFullForm,
                child: Text(
                  'Ubah di form lengkap',
                  style: AppStyles.caption.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            Expanded(
              child: TextButton(
                onPressed: _isSaving ? null : () => Navigator.pop(context),
                child: Text(
                  'Batal',
                  style: AppStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
