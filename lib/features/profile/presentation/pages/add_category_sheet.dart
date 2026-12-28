// ignore_for_file: curly_braces_in_flow_control_structures

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/utils/app_helpers.dart';
import 'package:cuan_track/features/category/domain/entities/category_entity.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_bloc.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_event.dart';

class AddCategorySheet extends StatefulWidget {
  final String initialType;
  const AddCategorySheet({super.key, this.initialType = 'expense'});

  @override
  State<AddCategorySheet> createState() => _AddCategorySheetState();
}

class _AddCategorySheetState extends State<AddCategorySheet> {
  final TextEditingController _nameController = TextEditingController();
  IconData _selectedIcon = Icons.shopping_bag;
  Color _selectedColor = const Color(0xFF27AE60);
  late String _selectedType;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  final List<IconData> _icons = [
    Icons.shopping_bag,
    Icons.directions_car,
    Icons.home,
    Icons.favorite,
    Icons.local_cafe,
    Icons.restaurant,
    Icons.airplanemode_active,
    Icons.payments,
    Icons.business_center,
    Icons.school,
  ];

  final List<Color> _colors = [
    const Color(0xFF27AE60),
    const Color(0xFF2563EB),
    const Color(0xFFEF4444),
    const Color(0xFFF59E0B),
    const Color(0xFF8B5CF6),
    const Color(0xFF4F46E5),
    const Color(0xFFEC4899),
  ];

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppDimens.radiusXL),
        ),
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: Column(
        children: [
          const SizedBox(height: AppDimens.s12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.hairlineStrong,
              borderRadius: BorderRadius.circular(AppDimens.radiusPill),
            ),
          ),
          const SizedBox(height: AppDimens.s12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimens.md),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(Icons.close_rounded, color: AppColors.textPrimary),
                  onPressed: () => Navigator.pop(context),
                ),
                Expanded(
                  child: Center(
                    child: Text('Tambah Kategori', style: AppStyles.heading3),
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
          ),
          const SizedBox(height: AppDimens.md),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                AppDimens.lg,
                0,
                AppDimens.lg,
                MediaQuery.of(context).viewInsets.bottom + AppDimens.xl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Jenis Kategori', style: AppStyles.sectionLabel),
                  const SizedBox(height: AppDimens.s12),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSection,
                      borderRadius: BorderRadius.circular(AppDimens.radiusM),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _buildTypeOption(
                            label: 'Pengeluaran',
                            value: 'expense',
                            activeColor: AppColors.negative,
                          ),
                        ),
                        const SizedBox(width: AppDimens.sm),
                        Expanded(
                          child: _buildTypeOption(
                            label: 'Pemasukan',
                            value: 'income',
                            activeColor: AppColors.positive,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppDimens.lg),
                  Text('Nama Kategori', style: AppStyles.sectionLabel),
                  const SizedBox(height: AppDimens.s12),
                  TextField(
                    controller: _nameController,
                    style: AppStyles.bodyText,
                    decoration: InputDecoration(
                      hintText: 'Misal: Belanja Bulanan',
                      hintStyle: AppStyles.bodyTextSecondary.copyWith(
                        color: AppColors.textMuted,
                      ),
                      filled: true,
                      fillColor: AppColors.surfaceSection,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppDimens.md,
                        vertical: AppDimens.md,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppDimens.radiusM),
                        borderSide: BorderSide(color: AppColors.hairline),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppDimens.radiusM),
                        borderSide: BorderSide(
                          color: AppColors.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppDimens.lg),
                  Text('Pilih Ikon', style: AppStyles.sectionLabel),
                  const SizedBox(height: AppDimens.s12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 5,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                        ),
                    itemCount: _icons.length,
                    itemBuilder: (context, index) {
                      final icon = _icons[index];
                      final isSelected = _selectedIcon == icon;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedIcon = icon),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.surfaceSection,
                            borderRadius: BorderRadius.circular(
                              AppDimens.radiusM,
                            ),
                            border: Border.all(
                              color: isSelected
                                  ? Colors.transparent
                                  : AppColors.hairline,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: AppColors.primary.withValues(
                                        alpha: 0.28,
                                      ),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Icon(
                            icon,
                            color: isSelected
                                ? AppColors.onPrimary
                                : AppColors.textSecondary,
                            size: 22,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppDimens.lg),
                  Text('Pilih Warna', style: AppStyles.sectionLabel),
                  const SizedBox(height: AppDimens.s12),
                  Wrap(
                    spacing: 14,
                    runSpacing: 14,
                    children: _colors.map((color) {
                      final isSelected = _selectedColor == color;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedColor = color),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: isSelected
                                ? Border.all(
                                    color: color.withValues(alpha: 0.35),
                                    width: 4,
                                    strokeAlign: BorderSide.strokeAlignOutside,
                                  )
                                : null,
                          ),
                          child: isSelected
                              ? const Icon(
                                  Icons.check_rounded,
                                  color: Colors.white,
                                  size: 20,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: AppDimens.xl),
                  CustomButton(
                    text: 'Simpan Kategori',
                    usePill: true,
                    gradient: AppColors.primaryButtonGradient,
                    onPressed: _saveCategory,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeOption({
    required String label,
    required String value,
    required Color activeColor,
  }) {
    final isSelected = _selectedType == value;
    return GestureDetector(
      onTap: () => setState(() => _selectedType = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: AppDimens.s12),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(AppDimens.radiusS + 2),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: AppStyles.bodyMedium.copyWith(
            color: isSelected ? Colors.white : AppColors.textSecondary,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  void _saveCategory() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      AppHelpers.showSnackBar(context, 'Anda belum login', isError: true);
      return;
    }

    if (_nameController.text.isEmpty) {
      AppHelpers.showSnackBar(
        context,
        'Nama kategori harus diisi',
        isError: true,
      );
      return;
    }

    String iconName = 'category_outlined';
    if (_selectedIcon == Icons.shopping_bag) {
      iconName = 'expense_shopping';
    } else if (_selectedIcon == Icons.directions_car)
      iconName = 'expense_transport';
    else if (_selectedIcon == Icons.home)
      iconName = 'expense_home';
    else if (_selectedIcon == Icons.favorite)
      iconName = 'expense_heart';
    else if (_selectedIcon == Icons.local_cafe)
      iconName = 'expense_cafe';
    else if (_selectedIcon == Icons.restaurant)
      iconName = 'expense_food';
    else if (_selectedIcon == Icons.airplanemode_active)
      iconName = 'expense_travel';
    else if (_selectedIcon == Icons.payments)
      iconName = 'income_salary';
    else if (_selectedIcon == Icons.business_center)
      iconName = 'income_business';
    else if (_selectedIcon == Icons.school)
      iconName = 'expense_education';

    final colorHex =
        '0xFF${_selectedColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

    final newCategory = CategoryEntity(
      id: '',
      userId: user.uid,
      name: _nameController.text.trim(),
      type: _selectedType,
      iconName: iconName,
      colorHex: colorHex,
    );

    context.read<CategoryBloc>().add(AddCategory(newCategory));

    AppHelpers.showSnackBar(context, 'Kategori berhasil ditambahkan');
    Navigator.pop(context);
  }
}
