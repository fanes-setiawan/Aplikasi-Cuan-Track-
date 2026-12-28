import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/utils/excel_helper.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../../../injection_container.dart';
import '../../../category/domain/repositories/category_repository.dart';
import '../../../payment_method/domain/repositories/payment_method_repository.dart';
import '../../domain/entities/transaction_entity.dart';
import '../../domain/repositories/transaction_repository.dart';

class ImportExcelScreen extends StatefulWidget {
  const ImportExcelScreen({super.key});

  @override
  State<ImportExcelScreen> createState() => _ImportExcelScreenState();
}

class _ImportExcelScreenState extends State<ImportExcelScreen> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _previewData = [];
  PlatformFile? _selectedFile;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return AppCanvasBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text('Import Transaksi Excel', style: AppStyles.heading3),
          centerTitle: true,
          elevation: 0,
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.textPrimary,
              size: AppDimens.iconM,
            ),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: _isLoading
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: AppColors.primary),
                    const SizedBox(height: AppDimens.md),
                    Text(
                      'Memproses data Excel...',
                      style: AppStyles.bodyTextSecondary,
                    ),
                  ],
                ),
              )
            : Column(
                children: [
                  _buildHeader(),
                  Expanded(
                    child: _previewData.isEmpty
                        ? _buildEmptyState()
                        : _buildPreviewList(),
                  ),
                  if (_previewData.isNotEmpty) _buildFooter(),
                ],
              ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimens.screenHorizontal,
        AppDimens.sm,
        AppDimens.screenHorizontal,
        AppDimens.s12,
      ),
      child: FintechCard(
        gradient: AppColors.aiAccentGradient,
        borderColor: AppColors.emeraldBorder,
        padding: const EdgeInsets.all(AppDimens.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FintechIconBadge(
                  icon: Icons.table_chart_outlined,
                  color: AppColors.emeraldBright,
                  size: 40,
                  iconSize: 20,
                ),
                const SizedBox(width: AppDimens.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Format File .xlsx', style: AppStyles.bodyMedium),
                      const SizedBox(height: 2),
                      Text(
                        'Gunakan template resmi agar kolom transaksi terbaca akurat. Hindari mengimpor file yang sama berulang kali.',
                        style: AppStyles.caption.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_selectedFile != null) ...[
              const SizedBox(height: AppDimens.s12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.s12,
                  vertical: AppDimens.sm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.heroPillBackground,
                  borderRadius: BorderRadius.circular(AppDimens.radiusM),
                  border: Border.all(color: AppColors.hairline),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.insert_drive_file_outlined,
                      color: AppColors.emeraldBright,
                      size: 16,
                    ),
                    const SizedBox(width: AppDimens.sm),
                    Expanded(
                      child: Text(
                        _selectedFile!.name,
                        style: AppStyles.caption.copyWith(
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppDimens.md),
            Row(
              children: [
                Expanded(
                  child: CustomButton(
                    text: 'Unduh Template',
                    isOutlined: true,
                    backgroundColor: AppColors.surfaceCard,
                    onPressed: _downloadTemplate,
                  ),
                ),
                const SizedBox(width: AppDimens.s12),
                Expanded(
                  child: CustomButton(
                    text: _selectedFile == null ? 'Pilih File' : 'Ganti File',
                    gradient: AppColors.primaryButtonGradient,
                    onPressed: _pickFile,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: EmptyState(
        title: 'Belum ada file dipilih',
        subtitle:
            'Pilih file .xlsx dari perangkat Anda untuk melihat pratinjau transaksi sebelum diimpor.',
      ),
    );
  }

  Widget _buildPreviewList() {
    double previewIncome = 0;
    double previewExpense = 0;
    for (final item in _previewData) {
      final amount = (item['amount'] as num).toDouble();
      if (item['type'] == 'income') {
        previewIncome += amount;
      } else {
        previewExpense += amount;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDimens.screenHorizontal,
            AppDimens.xs,
            AppDimens.screenHorizontal,
            AppDimens.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Text('Preview Data', style: AppStyles.cardTitle),
                    const SizedBox(width: AppDimens.sm),
                    FintechStatusBadge(
                      label: '${_previewData.length} baris',
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Hapus pilihan file',
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.negative,
                  size: 20,
                ),
                onPressed: () => setState(() {
                  _previewData = [];
                  _selectedFile = null;
                }),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDimens.screenHorizontal,
            0,
            AppDimens.screenHorizontal,
            AppDimens.s12,
          ),
          child: Row(
            children: [
              Expanded(
                child: FintechMetricTile(
                  label: 'Pemasukan',
                  value: AppHelpers.formatCurrencyIdr(previewIncome),
                  icon: Icons.arrow_upward_rounded,
                  accentColor: AppColors.positive,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FintechMetricTile(
                  label: 'Pengeluaran',
                  value: AppHelpers.formatCurrencyIdr(previewExpense),
                  icon: Icons.arrow_downward_rounded,
                  accentColor: AppColors.negative,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimens.screenHorizontal,
            ),
            child: FintechCard(
              padding: EdgeInsets.zero,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: AppDimens.xs),
                itemCount: _previewData.length,
                separatorBuilder: (context, index) => Divider(
                  height: 1,
                  color: AppColors.hairline,
                  indent: AppDimens.md,
                  endIndent: AppDimens.md,
                ),
                itemBuilder: (context, index) {
                  final item = _previewData[index];
                  final isIncome = item['type'] == 'income';
                  final amountColor = isIncome
                      ? AppColors.positive
                      : AppColors.negative;

                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimens.md,
                      vertical: AppDimens.s12,
                    ),
                    child: Row(
                      children: [
                        FintechIconBadge(
                          icon: isIncome
                              ? Icons.south_west_rounded
                              : Icons.north_east_rounded,
                          color: amountColor,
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
                                item['title'].toString(),
                                style: AppStyles.bodyMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${item['categoryName']} · ${item['paymentMethodName']}',
                                style: AppStyles.caption,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppDimens.sm),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${isIncome ? '+' : '-'}${AppHelpers.formatCurrencyIdr(item['amount'])}',
                              style: AppStyles.figureCompact.copyWith(
                                color: amountColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              DateFormat('dd MMM yyyy').format(item['date']),
                              style: AppStyles.caption.copyWith(fontSize: 11),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: AppDimens.s12),
      ],
    );
  }

  Widget _buildFooter() {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppDimens.screenHorizontal,
        AppDimens.s12,
        AppDimens.screenHorizontal,
        AppDimens.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceDeep,
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: CustomButton(
          text: 'Import ${_previewData.length} Transaksi',
          usePill: true,
          height: AppDimens.buttonHeightL,
          gradient: AppColors.primaryButtonGradient,
          onPressed: _isLoading ? () {} : _importData,
        ),
      ),
    );
  }

  Future<void> _downloadTemplate() async {
    try {
      await ExcelHelper.generateTemplate();
    } catch (e) {
      if (mounted) {
        AppHelpers.showSnackBar(
          context,
          'Gagal mengunduh template: $e',
          isError: true,
        );
      }
    }
  }

  Future<void> _pickFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
      );

      if (result != null) {
        setState(() => _isLoading = true);
        final file = result.files.first;
        final data = await ExcelHelper.parseExcelFile(file);

        setState(() {
          _selectedFile = file;
          _previewData = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        AppHelpers.showSnackBar(
          context,
          'Gagal membaca file: $e',
          isError: true,
        );
      }
    }
  }

  Future<void> _importData() async {
    if (_previewData.isEmpty || _isLoading) return;

    setState(() => _isLoading = true);

    try {
      final auth = sl<FirebaseAuth>();
      final userId = auth.currentUser?.uid;

      if (userId == null) {
        throw Exception('User tidak terautentikasi');
      }

      final categoryRepo = sl<CategoryRepository>();
      final paymentMethodRepo = sl<PaymentMethodRepository>();
      final transactionRepo = sl<TransactionRepository>();

      final categories = await categoryRepo.watchCategories(userId).first;
      final paymentMethods = await paymentMethodRepo
          .watchPaymentMethods(userId)
          .first;

      int successCount = 0;
      for (var item in _previewData) {
        final category = categories.firstWhere(
          (c) =>
              c.name.toLowerCase() ==
              item['categoryName'].toString().toLowerCase(),
          orElse: () => categories.first,
        );

        final paymentMethod = paymentMethods.firstWhere(
          (p) =>
              p.name.toLowerCase() ==
              item['paymentMethodName'].toString().toLowerCase(),
          orElse: () => paymentMethods.first,
        );

        final transaction = TransactionEntity(
          id: '',
          userId: userId,
          title: item['title'],
          amount: item['amount'],
          type: item['type'],
          categoryId: category.id,
          categoryName: category.name,
          paymentMethodId: paymentMethod.id,
          date: item['date'],
          notes: item['notes'],
        );

        await transactionRepo.addTransaction(transaction);
        successCount++;
      }

      if (mounted) {
        setState(() => _isLoading = false);
        AppHelpers.showSnackBar(
          context,
          'Berhasil mengimport $successCount transaksi',
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        AppHelpers.showSnackBar(
          context,
          'Gagal mengimport data: $e',
          isError: true,
        );
      }
    }
  }
}
