import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/services/pin_security_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/fintech_components.dart';

class ChangePinScreen extends StatefulWidget {
  final String? userIdOverride;
  final PinSecurityService? pinSecurityServiceOverride;

  const ChangePinScreen({
    super.key,
    this.userIdOverride,
    this.pinSecurityServiceOverride,
  });

  @override
  State<ChangePinScreen> createState() => _ChangePinScreenState();
}

class _ChangePinScreenState extends State<ChangePinScreen> {
  String _firstPin = '';
  String _confirmPin = '';
  bool _isConfirming = false;
  bool _hasMismatch = false;
  bool _isSaving = false;
  static const int _pinLength = 4;

  PinSecurityService get _pinSecurity =>
      widget.pinSecurityServiceOverride ?? PinSecurityService.instance;

  String? get _resolvedUid =>
      widget.userIdOverride ?? FirebaseAuth.instance.currentUser?.uid;

  void _onNumberPressed(int number) {
    if (_isSaving) return;
    setState(() {
      _hasMismatch = false;
      if (!_isConfirming) {
        if (_firstPin.length < _pinLength) {
          _firstPin += number.toString();
          if (_firstPin.length == _pinLength) {
            _isConfirming = true;
          }
        }
      } else {
        if (_confirmPin.length < _pinLength) {
          _confirmPin += number.toString();
          if (_confirmPin.length == _pinLength) {
            _verifyAndSave();
          }
        }
      }
    });
  }

  void _onDeletePressed() {
    if (_isSaving) return;
    setState(() {
      _hasMismatch = false;
      if (!_isConfirming) {
        if (_firstPin.isNotEmpty) {
          _firstPin = _firstPin.substring(0, _firstPin.length - 1);
        }
      } else {
        if (_confirmPin.isNotEmpty) {
          _confirmPin = _confirmPin.substring(0, _confirmPin.length - 1);
        } else if (_firstPin.isNotEmpty) {
          _isConfirming = false;
          _firstPin = _firstPin.substring(0, _firstPin.length - 1);
        }
      }
    });
  }

  Future<void> _verifyAndSave() async {
    if (_firstPin == _confirmPin) {
      final uid = _resolvedUid;
      if (uid == null || uid.isEmpty) {
        if (mounted) {
          AppHelpers.showSnackBar(
            context,
            'Sesi akun tidak ditemukan. Silakan masuk ulang.',
            isError: true,
          );
          setState(() {
            _firstPin = '';
            _confirmPin = '';
            _isConfirming = false;
          });
        }
        return;
      }

      setState(() => _isSaving = true);
      final saved = await _pinSecurity.setPin(uid, _firstPin);
      if (!mounted) return;
      setState(() => _isSaving = false);

      if (saved) {
        AppHelpers.showSnackBar(context, 'PIN berhasil disimpan!');
        Navigator.pop(context, true);
      } else {
        AppHelpers.showSnackBar(
          context,
          'Gagal menyimpan PIN secara aman. Silakan coba lagi.',
          isError: true,
        );
        setState(() {
          _firstPin = '';
          _confirmPin = '';
          _isConfirming = false;
        });
      }
    } else {
      AppHelpers.showSnackBar(
        context,
        'PIN tidak cocok, silakan coba lagi',
        isError: true,
      );
      setState(() {
        _firstPin = '';
        _confirmPin = '';
        _isConfirming = false;
        _hasMismatch = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final currentPinDisplay = _isConfirming ? _confirmPin : _firstPin;

    return AppCanvasBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.hairline),
              ),
              child: Icon(
                Icons.chevron_left_rounded,
                color: AppColors.textPrimary,
                size: 22,
              ),
            ),
            onPressed: _isSaving ? null : () => Navigator.pop(context),
          ),
          centerTitle: true,
          title: FintechStatusBadge(
            label: _isConfirming ? 'Langkah 2 dari 2' : 'Langkah 1 dari 2',
            color: AppColors.primary,
          ),
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.lg,
                  vertical: AppDimens.md,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - AppDimens.xl).clamp(
                      0.0,
                      double.infinity,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        children: [
                          const SizedBox(height: AppDimens.sm),
                          FintechIconBadge(
                            icon: _isConfirming
                                ? Icons.verified_user_outlined
                                : Icons.lock_outline_rounded,
                            color: _hasMismatch
                                ? AppColors.negative
                                : AppColors.primary,
                            size: 64,
                            iconSize: 30,
                            isCircle: true,
                          ),
                          const SizedBox(height: AppDimens.md),
                          Text(
                            _isConfirming
                                ? 'Konfirmasi PIN Baru'
                                : 'Setel PIN Baru',
                            style: AppStyles.heading1.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppDimens.xs),
                          Text(
                            _isConfirming
                                ? 'Masukkan kembali 4 digit PIN Anda'
                                : 'Pilih 4 digit angka untuk mengamankan data Anda',
                            style: AppStyles.bodyTextSecondary,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppDimens.lg),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(_pinLength, (index) {
                              final isActive = index < currentPinDisplay.length;
                              return AnimatedContainer(
                                duration: AppDimens.durationFast,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: AppDimens.sm,
                                ),
                                width: 52,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: isActive
                                      ? AppColors.emeraldTint
                                      : AppColors.surfaceCard,
                                  borderRadius: BorderRadius.circular(
                                    AppDimens.radiusM,
                                  ),
                                  border: Border.all(
                                    color: _hasMismatch
                                        ? AppColors.negative
                                        : isActive
                                        ? AppColors.primary
                                        : AppColors.hairlineStrong,
                                    width: isActive ? 1.5 : 1,
                                  ),
                                ),
                                child: Center(
                                  child: AnimatedContainer(
                                    duration: AppDimens.durationFast,
                                    width: isActive ? 12 : 8,
                                    height: isActive ? 12 : 8,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: _hasMismatch
                                          ? AppColors.negative
                                          : isActive
                                          ? AppColors.primary
                                          : AppColors.surfaceElevated,
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                          if (_hasMismatch) ...[
                            const SizedBox(height: AppDimens.s12),
                            Text(
                              'PIN tidak cocok, silakan masukkan ulang.',
                              style: AppStyles.caption.copyWith(
                                color: AppColors.negative,
                              ),
                            ),
                          ],
                          if (_isSaving) ...[
                            const SizedBox(height: AppDimens.md),
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppDimens.lg),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: Column(
                          children: [
                            _buildNumRow([1, 2, 3]),
                            const SizedBox(height: AppDimens.s12),
                            _buildNumRow([4, 5, 6]),
                            const SizedBox(height: AppDimens.s12),
                            _buildNumRow([7, 8, 9]),
                            const SizedBox(height: AppDimens.s12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const SizedBox(width: 68, height: 68),
                                _buildNumButton(0),
                                _buildDeleteButton(),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppDimens.md),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildNumRow(List<int> numbers) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: numbers.map((n) => _buildNumButton(n)).toList(),
    );
  }

  Widget _buildNumButton(int number) {
    return Material(
      color: AppColors.surfaceCard,
      shape: CircleBorder(
        side: BorderSide(color: AppColors.hairline, width: 1),
      ),
      child: InkWell(
        onTap: _isSaving ? null : () => _onNumberPressed(number),
        customBorder: const CircleBorder(),
        splashColor: AppColors.emeraldTint,
        child: SizedBox(
          width: 68,
          height: 68,
          child: Center(
            child: Text(
              number.toString(),
              style: AppStyles.figureLarge.copyWith(
                fontSize: 24,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeleteButton() {
    return Material(
      color: AppColors.surfaceElevated,
      shape: CircleBorder(
        side: BorderSide(color: AppColors.hairline, width: 1),
      ),
      child: InkWell(
        onTap: _isSaving ? null : _onDeletePressed,
        customBorder: const CircleBorder(),
        splashColor: AppColors.emeraldTint,
        child: SizedBox(
          width: 68,
          height: 68,
          child: Center(
            child: Icon(
              Icons.backspace_outlined,
              size: 22,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
