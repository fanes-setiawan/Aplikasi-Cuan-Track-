import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/constants/app_dimens.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/fintech_components.dart';

class TransactionMapDetailScreen extends StatelessWidget {
  const TransactionMapDetailScreen({super.key});

  static const CameraPosition _initialPosition = CameraPosition(
    target: LatLng(-6.2088, 106.8456),
    zoom: 16.0,
  );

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
            icon: Icon(Icons.close_rounded, color: AppColors.textPrimary),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text('Detail Transaksi', style: AppStyles.heading3),
          centerTitle: true,
          actions: [
            IconButton(
              icon: Icon(Icons.share_outlined, color: AppColors.textPrimary),
              onPressed: () {},
            ),
          ],
        ),
        body: Column(
          children: [
            SizedBox(
              height: 230,
              child: GoogleMap(
                initialCameraPosition: _initialPosition,
                zoomControlsEnabled: false,
                myLocationButtonEnabled: false,
                markers: {
                  const Marker(
                    markerId: MarkerId('detail_1'),
                    position: LatLng(-6.2088, 106.8456),
                  ),
                },
              ),
            ),
            Expanded(
              child: Container(
                transform: Matrix4.translationValues(0.0, -20.0, 0.0),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppDimens.radiusXL),
                  ),
                  border: Border(top: BorderSide(color: AppColors.hairline)),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppDimens.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          FintechIconBadge(
                            icon: Icons.coffee_rounded,
                            color: AppColors.primary,
                            size: 52,
                            iconSize: 26,
                          ),
                          const SizedBox(width: AppDimens.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Kopi Kenangan',
                                  style: AppStyles.heading2,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Makanan & Minuman',
                                  style: AppStyles.bodyTextSecondary,
                                ),
                                const SizedBox(height: 6),
                                FintechStatusBadge(
                                  label: 'Pengeluaran',
                                  color: AppColors.negative,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDimens.lg),
                      Text(
                        '-Rp 25.000',
                        style: AppStyles.figureHero.copyWith(
                          color: AppColors.negative,
                        ),
                      ),
                      const SizedBox(height: AppDimens.lg),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSection,
                          borderRadius: BorderRadius.circular(
                            AppDimens.radiusL,
                          ),
                        ),
                        child: Column(
                          children: [
                            _buildDetailRow(
                              Icons.calendar_today_outlined,
                              'Tanggal',
                              '26 Agustus 2024 · 08:15',
                            ),
                            const FintechHairlineDivider(indent: 52),
                            _buildDetailRow(
                              Icons.location_on_outlined,
                              'Lokasi',
                              'Jl. Sudirman No. 45, Jakarta Pusat',
                            ),
                            const FintechHairlineDivider(indent: 52),
                            _buildDetailRow(
                              Icons.notes_rounded,
                              'Catatan',
                              'Ngopi sebelum kerja',
                            ),
                            const FintechHairlineDivider(indent: 52),
                            _buildDetailRow(
                              Icons.payment_rounded,
                              'Metode Pembayaran',
                              'Dompet Digital',
                            ),
                            const FintechHairlineDivider(indent: 52),
                            _buildDetailRow(
                              Icons.local_offer_outlined,
                              'Tag',
                              'Kopi, Harian',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppDimens.lg),
                      Text('Foto Struk', style: AppStyles.sectionLabel),
                      const SizedBox(height: AppDimens.sm),
                      Row(
                        children: [
                          Container(
                            width: 64,
                            height: 82,
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSection,
                              borderRadius: BorderRadius.circular(
                                AppDimens.radiusM,
                              ),
                            ),
                            child: Icon(
                              Icons.receipt_long_outlined,
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(width: AppDimens.s12),
                          Container(
                            width: 64,
                            height: 82,
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSection,
                              border: Border.all(color: AppColors.hairline),
                              borderRadius: BorderRadius.circular(
                                AppDimens.radiusM,
                              ),
                            ),
                            child: Icon(
                              Icons.add_rounded,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDimens.xl),
                      CustomButton(
                        text: 'Edit Transaksi',
                        usePill: true,
                        gradient: AppColors.primaryButtonGradient,
                        onPressed: () {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.md,
        vertical: AppDimens.s12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.textMuted, size: 20),
          const SizedBox(width: AppDimens.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppStyles.caption),
                const SizedBox(height: 2),
                Text(value, style: AppStyles.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
