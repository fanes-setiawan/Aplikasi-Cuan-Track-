import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/constants/app_dimens.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/fintech_components.dart';
import 'transaction_map_detail_screen.dart';
import 'package:permission_handler/permission_handler.dart';

class FinancialTimelineScreen extends StatefulWidget {
  const FinancialTimelineScreen({super.key});

  @override
  State<FinancialTimelineScreen> createState() =>
      _FinancialTimelineScreenState();
}

class _FinancialTimelineScreenState extends State<FinancialTimelineScreen> {
  int _selectedFilterIndex = 0;
  final List<String> _filters = [
    'Hari ini',
    'Minggu ini',
    'Bulan ini',
    'Semua',
  ];

  // Initial location (Jakarta)
  static const CameraPosition _initialPosition = CameraPosition(
    target: LatLng(-6.2088, 106.8456),
    zoom: 14.4746,
  );

  bool _hasLocationPermission = false;

  @override
  void initState() {
    super.initState();
    _requestLocationPermission();
  }

  Future<void> _requestLocationPermission() async {
    final status = await Permission.location.request();
    if (status.isGranted && mounted) {
      setState(() {
        _hasLocationPermission = true;
      });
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
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.textPrimary,
              size: 20,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text('Linimasa Keuangan', style: AppStyles.heading3),
          centerTitle: true,
          actions: [
            IconButton(
              icon: Icon(
                Icons.filter_alt_outlined,
                color: AppColors.textPrimary,
              ),
              onPressed: () {},
            ),
          ],
        ),
        body: Column(
          children: [
            _buildFilters(),
            Expanded(
              child: Stack(
                children: [
                  GoogleMap(
                    initialCameraPosition: _initialPosition,
                    zoomControlsEnabled: false,
                    myLocationEnabled: _hasLocationPermission,
                    myLocationButtonEnabled: _hasLocationPermission,
                    markers: _createMarkers(),
                  ),
                  Positioned(
                    bottom: AppDimens.md,
                    left: AppDimens.md,
                    right: AppDimens.md,
                    child: _buildSummaryCard(),
                  ),
                ],
              ),
            ),
            Expanded(child: _buildTimelineList()),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.md,
        vertical: AppDimens.sm,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List.generate(_filters.length, (index) {
            final isSelected = _selectedFilterIndex == index;
            return GestureDetector(
              onTap: () {
                setState(() {
                  _selectedFilterIndex = index;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const EdgeInsets.only(right: AppDimens.sm),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.md,
                  vertical: AppDimens.sm,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.surfaceGlass,
                  borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                  border: Border.all(
                    color: isSelected ? Colors.transparent : AppColors.hairline,
                  ),
                ),
                child: Text(
                  _filters[index],
                  style: AppStyles.caption.copyWith(
                    color: isSelected
                        ? AppColors.onPrimary
                        : AppColors.textSecondary,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Set<Marker> _createMarkers() {
    return {
      const Marker(
        markerId: MarkerId('1'),
        position: LatLng(-6.2088, 106.8456),
        infoWindow: InfoWindow(title: 'Kopi Kenangan', snippet: 'Rp 25.000'),
      ),
      const Marker(
        markerId: MarkerId('2'),
        position: LatLng(-6.2188, 106.8356),
        infoWindow: InfoWindow(title: 'Superindo', snippet: 'Rp 85.000'),
      ),
    };
  }

  Widget _buildSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(AppDimens.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppDimens.radiusL),
        border: Border.all(color: AppColors.hairline),
        boxShadow: AppColors.cardShadow,
      ),
      child: Row(
        children: [
          FintechIconBadge(
            icon: Icons.account_balance_wallet_rounded,
            color: AppColors.primary,
            size: 42,
            iconSize: 20,
          ),
          const SizedBox(width: AppDimens.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Pengeluaran Hari Ini', style: AppStyles.caption),
                const SizedBox(height: 2),
                Text('Rp 185.000', style: AppStyles.figureMedium),
                Text('7 transaksi', style: AppStyles.caption),
              ],
            ),
          ),
          Icon(Icons.show_chart_rounded, color: AppColors.primary, size: 32),
        ],
      ),
    );
  }

  Widget _buildTimelineList() {
    return ListView(
      padding: const EdgeInsets.all(AppDimens.md),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppDimens.s12),
          child: Text('Hari Ini, 26 Agustus 2024', style: AppStyles.heading3),
        ),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceSection,
            borderRadius: BorderRadius.circular(AppDimens.radiusL),
          ),
          child: Column(
            children: [
              _buildTimelineItem(
                '08:15',
                'Kopi Kenangan',
                'Makanan & Minuman',
                '-Rp 25.000',
                Icons.coffee_rounded,
                const Color(0xFFF59E0B),
              ),
              const FintechHairlineDivider(indent: 66),
              _buildTimelineItem(
                '11:42',
                'Superindo Supermarket',
                'Belanja',
                '-Rp 85.000',
                Icons.shopping_cart_rounded,
                AppColors.positive,
              ),
              const FintechHairlineDivider(indent: 66),
              _buildTimelineItem(
                '15:20',
                'SPBU Pertamina',
                'Transportasi',
                '-Rp 75.000',
                Icons.local_gas_station_rounded,
                const Color(0xFF8B5CF6),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTimelineItem(
    String time,
    String title,
    String category,
    String amount,
    IconData icon,
    Color color,
  ) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          AppMotion.route(const TransactionMapDetailScreen()),
        );
      },
      borderRadius: BorderRadius.circular(AppDimens.radiusL),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimens.md,
          vertical: AppDimens.s12,
        ),
        child: Row(
          children: [
            SizedBox(width: 38, child: Text(time, style: AppStyles.metaMono)),
            const SizedBox(width: AppDimens.xs),
            FintechIconBadge(icon: icon, color: color, size: 38, iconSize: 18),
            const SizedBox(width: AppDimens.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    category,
                    style: AppStyles.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppDimens.sm),
            Text(
              amount,
              style: AppStyles.figureCompact.copyWith(
                color: AppColors.negative,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textMuted,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}
