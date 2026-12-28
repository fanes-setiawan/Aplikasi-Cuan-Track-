import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../domain/entities/savings_category_entity.dart';
import '../bloc/savings_category_bloc.dart';
import '../bloc/savings_category_event.dart';

class AddSavingsCategorySheet extends StatefulWidget {
  final SavingsCategoryEntity? category;
  final String? userIdOverride;

  const AddSavingsCategorySheet({
    super.key,
    this.category,
    this.userIdOverride,
  });

  @override
  State<AddSavingsCategorySheet> createState() =>
      _AddSavingsCategorySheetState();
}

class _AddSavingsCategorySheetState extends State<AddSavingsCategorySheet> {
  final TextEditingController _nameController = TextEditingController();
  IconData _selectedIcon = Icons.savings;
  Color _selectedColor = AppColors.primary;

  @override
  void initState() {
    super.initState();
    if (widget.category != null) {
      _nameController.text = widget.category!.name;
      _selectedIcon = AppHelpers.getCategoryIcon(widget.category!.iconName);
      try {
        _selectedColor = Color(int.parse(widget.category!.colorHex));
      } catch (_) {
        _selectedColor = AppColors.primary;
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  final List<IconData> _icons = const [
    Icons.savings,
    Icons.flight_takeoff,
    Icons.laptop_mac,
    Icons.home,
    Icons.directions_car,
    Icons.school,
    Icons.favorite,
    Icons.shopping_bag,
    Icons.restaurant,
    Icons.local_hospital,
    Icons.camera_alt,
    Icons.phone_iphone,
    Icons.watch_later,
    Icons.sports_esports,
  ];

  final List<Color> _colors = const [
    Color(0xFF10B981),
    Color(0xFF3B82F6),
    Color(0xFFEF5350),
    Color(0xFFF59E0B),
    Color(0xFF8B5CF6),
    Color(0xFF4F46E5),
    Color(0xFFEC4899),
    Color(0xFF14B8A6),
    Color(0xFFF97316),
    Color(0xFF64748B),
  ];

  String _getIconName(IconData icon) {
    if (icon == Icons.savings) return 'savings';
    if (icon == Icons.flight_takeoff) return 'travel';
    if (icon == Icons.laptop_mac) return 'electronics';
    if (icon == Icons.home) return 'home';
    if (icon == Icons.directions_car) return 'transport';
    if (icon == Icons.school) return 'education';
    if (icon == Icons.favorite) return 'heart';
    if (icon == Icons.shopping_bag) return 'shopping';
    if (icon == Icons.restaurant) return 'food';
    if (icon == Icons.local_hospital) return 'health';
    if (icon == Icons.camera_alt) return 'camera';
    if (icon == Icons.phone_iphone) return 'phone';
    if (icon == Icons.watch_later) return 'bonus';
    if (icon == Icons.sports_esports) return 'entertainment';
    return 'savings';
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.category != null;

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimens.radiusXL),
        ),
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: Column(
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
          const SizedBox(height: AppDimens.sm),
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
                    child: Text(
                      isEdit ? 'Edit Tujuan Nabung' : 'Tambah Tujuan Nabung',
                      style: AppStyles.heading3,
                    ),
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.hairline),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimens.screenHorizontal),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'NAMA TUJUAN',
                    style: AppStyles.caption.copyWith(
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.9,
                    ),
                  ),
                  const SizedBox(height: AppDimens.sm),
                  TextField(
                    controller: _nameController,
                    style: AppStyles.bodyText,
                    decoration: const InputDecoration(
                      hintText: 'Misal: Beli Laptop Baru, Liburan...',
                    ),
                  ),
                  const SizedBox(height: AppDimens.lg),
                  Text(
                    'PILIH IKON',
                    style: AppStyles.caption.copyWith(
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.9,
                    ),
                  ),
                  const SizedBox(height: AppDimens.s12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 5,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                        ),
                    itemCount: _icons.length,
                    itemBuilder: (context, index) {
                      final icon = _icons[index];
                      final isSelected = _selectedIcon == icon;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedIcon = icon),
                        child: AnimatedContainer(
                          duration: AppDimens.durationFast,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? _selectedColor.withValues(alpha: 0.2)
                                : AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(
                              AppDimens.radiusM,
                            ),
                            border: Border.all(
                              color: isSelected
                                  ? _selectedColor
                                  : AppColors.hairline,
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Icon(
                            icon,
                            color: isSelected
                                ? _selectedColor
                                : AppColors.textSecondary,
                            size: 22,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppDimens.lg),
                  Text(
                    'PILIH WARNA',
                    style: AppStyles.caption.copyWith(
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.9,
                    ),
                  ),
                  const SizedBox(height: AppDimens.s12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: _colors.map((color) {
                      final isSelected =
                          _selectedColor.toARGB32() == color.toARGB32();
                      return GestureDetector(
                        onTap: () => setState(() => _selectedColor = color),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: isSelected
                                ? Border.all(color: Colors.white, width: 2.5)
                                : null,
                          ),
                          child: isSelected
                              ? const Icon(
                                  Icons.check_rounded,
                                  color: Colors.white,
                                  size: 18,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: AppDimens.xl),
                  CustomButton(
                    text: isEdit ? 'Update Tujuan' : 'Simpan Tujuan',
                    usePill: true,
                    height: AppDimens.buttonHeightL,
                    gradient: AppColors.primaryButtonGradient,
                    onPressed: _submitCategory,
                  ),
                  if (isEdit) ...[
                    const SizedBox(height: AppDimens.s12),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: () {
                          final userId =
                              widget.userIdOverride ??
                              FirebaseAuth.instance.currentUser?.uid;
                          if (userId != null) {
                            context.read<SavingsCategoryBloc>().add(
                              DeleteSavingsCategory(
                                userId,
                                widget.category!.id,
                              ),
                            );
                            Navigator.pop(context);
                          }
                        },
                        child: Text(
                          'Hapus Tujuan',
                          style: AppStyles.bodyMedium.copyWith(
                            color: AppColors.negative,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppDimens.md),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _submitCategory() {
    final trimmed = _nameController.text.trim();
    if (trimmed.isEmpty) {
      AppHelpers.showSnackBar(
        context,
        'Nama tujuan tidak boleh kosong',
        isError: true,
      );
      return;
    }

    final userId =
        widget.userIdOverride ?? FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;

    final colorHex =
        '0xFF${_selectedColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

    final category = SavingsCategoryEntity(
      id: widget.category?.id ?? '',
      userId: userId,
      name: trimmed,
      iconName: _getIconName(_selectedIcon),
      colorHex: colorHex,
    );

    if (widget.category != null) {
      context.read<SavingsCategoryBloc>().add(UpdateSavingsCategory(category));
    } else {
      context.read<SavingsCategoryBloc>().add(AddSavingsCategory(category));
    }

    Navigator.pop(context);
  }
}
