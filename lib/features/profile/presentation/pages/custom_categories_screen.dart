import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:cuan_track/features/category/presentation/bloc/category_bloc.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_event.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_state.dart';
import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/fintech_components.dart';
import 'add_category_sheet.dart';

class CustomCategoriesScreen extends StatefulWidget {
  const CustomCategoriesScreen({super.key});

  @override
  State<CustomCategoriesScreen> createState() => _CustomCategoriesScreenState();
}

class _CustomCategoriesScreenState extends State<CustomCategoriesScreen> {
  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      context.read<CategoryBloc>().add(LoadCategories(user.uid));
    }
  }

  void _openAddCategory(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const AddCategorySheet(),
    );
  }

  Color _parseColor(String hex) {
    try {
      return Color(int.parse(hex));
    } catch (_) {
      return AppColors.primary;
    }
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
          title: Text('Kategori Kustom', style: AppStyles.heading3),
        ),
        body: BlocBuilder<CategoryBloc, CategoryState>(
          builder: (context, state) {
            if (state is CategoryLoading || state is CategoryInitial) {
              return Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            } else if (state is CategoryError) {
              return Center(
                child: EmptyState(
                  title: 'Gagal memuat kategori',
                  subtitle: state.message,
                ),
              );
            } else if (state is CategoryLoaded) {
              final categories = state.categories;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppDimens.screenHorizontal,
                  AppDimens.sm,
                  AppDimens.screenHorizontal,
                  AppDimens.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FintechSectionHeader(
                      title: 'Daftar Kategori',
                      trailing: FintechStatusBadge(
                        label: '${categories.length} kategori',
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: AppDimens.s12),
                    if (categories.isEmpty)
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSection,
                          borderRadius: BorderRadius.circular(
                            AppDimens.radiusXL,
                          ),
                        ),
                        child: EmptyState(
                          title: 'Belum ada kategori',
                          subtitle:
                              'Tambahkan kategori khusus untuk pemasukan atau pengeluaran Anda.',
                          actionLabel: 'Tambah Kategori Baru',
                          onAction: () => _openAddCategory(context),
                        ),
                      )
                    else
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
                            children: categories.asMap().entries.map((entry) {
                              final idx = entry.key;
                              final cat = entry.value;
                              final isLast = idx == categories.length - 1;
                              final catColor = _parseColor(cat.colorHex);
                              return Column(
                                children: [
                                  _buildCategoryRow(
                                    id: cat.id,
                                    icon: _getIconForName(cat.iconName),
                                    name: cat.name,
                                    description: cat.type == 'income'
                                        ? 'Pemasukan'
                                        : 'Pengeluaran',
                                    iconColor: catColor,
                                    context: context,
                                  ),
                                  if (!isLast)
                                    const FintechHairlineDivider(indent: 68),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    const SizedBox(height: AppDimens.lg),
                    CustomButton(
                      text: 'Tambah Kategori Baru',
                      usePill: true,
                      height: AppDimens.buttonHeightL,
                      gradient: AppColors.primaryButtonGradient,
                      icon: Icon(
                        Icons.add_rounded,
                        color: AppColors.onPrimary,
                        size: 20,
                      ),
                      onPressed: () => _openAddCategory(context),
                    ),
                  ],
                ),
              );
            }
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }

  IconData _getIconForName(String name) {
    if (name.contains('salary')) return Icons.payments_outlined;
    if (name.contains('bonus')) return Icons.stars_outlined;
    if (name.contains('invest')) return Icons.show_chart_outlined;
    if (name.contains('food')) return Icons.fastfood_outlined;
    if (name.contains('transport')) return Icons.directions_car_outlined;
    if (name.contains('shopping')) return Icons.shopping_bag_outlined;
    if (name.contains('entertainment')) return Icons.sports_esports_outlined;
    return Icons.category_outlined;
  }

  Widget _buildCategoryRow({
    required String id,
    required IconData icon,
    required String name,
    required String description,
    required Color iconColor,
    required BuildContext context,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.md,
        vertical: AppDimens.s12,
      ),
      child: Row(
        children: [
          FintechIconBadge(
            icon: icon,
            color: iconColor,
            size: 42,
            iconSize: 20,
            isCircle: true,
          ),
          const SizedBox(width: AppDimens.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: AppStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Hapus kategori',
            icon: Icon(
              Icons.delete_outline_rounded,
              color: AppColors.negative,
              size: 20,
            ),
            onPressed: () {
              final user = FirebaseAuth.instance.currentUser;
              if (user != null) {
                context.read<CategoryBloc>().add(
                  DeleteCategory(userId: user.uid, categoryId: id),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}
