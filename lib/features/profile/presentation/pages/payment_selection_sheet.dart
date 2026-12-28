import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/constants/app_dimens.dart';
import '../../../../core/widgets/fintech_components.dart';

class PaymentSelectionSheet extends StatefulWidget {
  const PaymentSelectionSheet({super.key});

  @override
  State<PaymentSelectionSheet> createState() => _PaymentSelectionSheetState();
}

class _PaymentSelectionSheetState extends State<PaymentSelectionSheet> {
  String _selectedCategory = 'Rekening Bank';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  final List<Map<String, dynamic>> _providers = [
    {
      'name': 'Bank BCA',
      'category': 'Rekening Bank',
      'icon': Icons.account_balance_rounded,
      'iconColor': const Color(0xFF2563EB),
    },
    {
      'name': 'Bank Mandiri',
      'category': 'Rekening Bank',
      'icon': Icons.account_balance_rounded,
      'iconColor': const Color(0xFFD97706),
    },
    {
      'name': 'Bank BNI',
      'category': 'Rekening Bank',
      'icon': Icons.account_balance_rounded,
      'iconColor': const Color(0xFFE11D48),
    },
    {
      'name': 'Bank BRI',
      'category': 'Rekening Bank',
      'icon': Icons.account_balance_rounded,
      'iconColor': const Color(0xFF1D4ED8),
    },
    {
      'name': 'GoPay',
      'category': 'E-Wallet',
      'icon': Icons.account_balance_wallet_rounded,
      'iconColor': const Color(0xFF059669),
    },
    {
      'name': 'OVO',
      'category': 'E-Wallet',
      'icon': Icons.account_balance_wallet_rounded,
      'iconColor': const Color(0xFF7C3AED),
    },
    {
      'name': 'Dana',
      'category': 'E-Wallet',
      'icon': Icons.account_balance_wallet_rounded,
      'iconColor': const Color(0xFF2563EB),
    },
    {
      'name': 'ShopeePay',
      'category': 'E-Wallet',
      'icon': Icons.account_balance_wallet_rounded,
      'iconColor': const Color(0xFFEA580C),
    },
    {
      'name': 'Tunai Pribadi',
      'category': 'Tunai',
      'icon': Icons.payments_outlined,
      'iconColor': const Color(0xFF10B981),
    },
  ];

  List<Map<String, dynamic>> get _filteredProviders {
    return _providers.where((p) {
      final matchesCategory = p['category'] == _selectedCategory;
      final matchesSearch = (p['name'] as String).toLowerCase().contains(
        _searchQuery.toLowerCase(),
      );
      return matchesCategory && matchesSearch;
    }).toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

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
                    child: Text(
                      'Pilih Metode Pembayaran',
                      style: AppStyles.heading3,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
          ),
          const SizedBox(height: AppDimens.md),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppDimens.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tipe Akun', style: AppStyles.sectionLabel),
                  const SizedBox(height: AppDimens.s12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildCategoryItem(
                          'Rekening Bank',
                          Icons.account_balance_rounded,
                        ),
                      ),
                      const SizedBox(width: AppDimens.sm),
                      Expanded(
                        child: _buildCategoryItem(
                          'E-Wallet',
                          Icons.account_balance_wallet_outlined,
                        ),
                      ),
                      const SizedBox(width: AppDimens.sm),
                      Expanded(
                        child: _buildCategoryItem(
                          'Tunai',
                          Icons.payments_outlined,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppDimens.lg),
                  TextField(
                    controller: _searchController,
                    style: AppStyles.bodyText,
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Cari penyedia layanan...',
                      hintStyle: AppStyles.bodyTextSecondary.copyWith(
                        color: AppColors.textMuted,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: AppColors.textMuted,
                        size: 20,
                      ),
                      filled: true,
                      fillColor: AppColors.surfaceSection,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppDimens.md,
                        vertical: AppDimens.s12,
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
                  Text('Penyedia Layanan', style: AppStyles.sectionLabel),
                  const SizedBox(height: AppDimens.s12),
                  if (_filteredProviders.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        vertical: AppDimens.xl,
                        horizontal: AppDimens.md,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSection,
                        borderRadius: BorderRadius.circular(AppDimens.radiusL),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.search_off_rounded,
                            size: 40,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(height: AppDimens.sm),
                          Text(
                            'Penyedia tidak ditemukan',
                            style: AppStyles.bodyTextSecondary,
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSection,
                        borderRadius: BorderRadius.circular(AppDimens.radiusL),
                      ),
                      child: Column(
                        children: [
                          for (
                            int i = 0;
                            i < _filteredProviders.length;
                            i++
                          ) ...[
                            if (i > 0) const FintechHairlineDivider(indent: 66),
                            _buildProviderItem(
                              _filteredProviders[i]['name'] as String,
                              _filteredProviders[i]['icon'] as IconData,
                              _filteredProviders[i]['iconColor'] as Color,
                            ),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: AppDimens.lg),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDimens.lg,
                AppDimens.sm,
                AppDimens.lg,
                AppDimens.md,
              ),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: BorderSide(color: AppColors.hairlineStrong),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                    ),
                  ),
                  child: Text(
                    'Batal',
                    style: AppStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryItem(String title, IconData icon) {
    final isSelected = _selectedCategory == title;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedCategory = title;
          _searchQuery = '';
          _searchController.clear();
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(
          vertical: AppDimens.md,
          horizontal: AppDimens.xs,
        ),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.emeraldTint : AppColors.surfaceSection,
          borderRadius: BorderRadius.circular(AppDimens.radiusM),
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isSelected ? AppColors.primary : AppColors.textSecondary,
              size: 24,
            ),
            const SizedBox(height: AppDimens.xs),
            Text(
              title,
              style: AppStyles.badgeText.copyWith(
                color: isSelected
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProviderItem(String name, IconData icon, Color iconColor) {
    return InkWell(
      onTap: () => Navigator.pop(context, name),
      borderRadius: BorderRadius.circular(AppDimens.radiusL),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimens.md,
          vertical: AppDimens.s12,
        ),
        child: Row(
          children: [
            FintechIconBadge(
              icon: icon,
              color: iconColor,
              size: 40,
              iconSize: 20,
            ),
            const SizedBox(width: AppDimens.s12),
            Expanded(
              child: Text(
                name,
                style: AppStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                ),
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
    );
  }
}
