import 'package:flutter/material.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/fintech_components.dart';

class PinLockScreen extends StatefulWidget {
  final Function(String) onPinCompleted;
  final VoidCallback onBiometricPressed;
  final VoidCallback? onForgotPin;
  final bool showBiometric;
  final int resetToken;
  final String? errorMessage;
  final Duration? cooldownRemaining;
  final bool isBusy;

  const PinLockScreen({
    super.key,
    required this.onPinCompleted,
    required this.onBiometricPressed,
    this.onForgotPin,
    this.showBiometric = true,
    this.resetToken = 0,
    this.errorMessage,
    this.cooldownRemaining,
    this.isBusy = false,
  });

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  String _pin = '';
  static const int _pinLength = 4;

  bool get _isLockedOut =>
      widget.cooldownRemaining != null &&
      widget.cooldownRemaining! > Duration.zero;

  bool get _inputDisabled => _isLockedOut || widget.isBusy;

  @override
  void didUpdateWidget(covariant PinLockScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.resetToken != oldWidget.resetToken && _pin.isNotEmpty) {
      setState(() {
        _pin = '';
      });
    }
  }

  void _onNumberPressed(int number) {
    if (_inputDisabled) return;
    if (_pin.length < _pinLength) {
      setState(() {
        _pin += number.toString();
      });

      if (_pin.length == _pinLength) {
        widget.onPinCompleted(_pin);
      }
    }
  }

  void _onDeletePressed() {
    if (_inputDisabled) return;
    if (_pin.isNotEmpty) {
      setState(() {
        _pin = _pin.substring(0, _pin.length - 1);
      });
    }
  }

  String _formatCooldown(Duration duration) {
    final totalSeconds = duration.inSeconds.clamp(1, 3600);
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    if (minutes > 0) {
      return '$minutes mnt ${seconds.toString().padLeft(2, '0')} dtk';
    }
    return '$seconds detik';
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final bool hasError =
        _isLockedOut ||
        (widget.errorMessage != null && widget.errorMessage!.isNotEmpty);

    return AppCanvasBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            Positioned(
              top: -100,
              left: 0,
              right: 0,
              height: 320,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: AppColors.ambientEmeraldGlow,
                ),
              ),
            ),
            SafeArea(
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
                              const SizedBox(height: AppDimens.md),
                              FintechIconBadge(
                                icon: _isLockedOut
                                    ? Icons.timer_off_outlined
                                    : Icons.shield_outlined,
                                color: hasError
                                    ? AppColors.negative
                                    : AppColors.primary,
                                size: 64,
                                iconSize: 30,
                                isCircle: true,
                              ),
                              const SizedBox(height: AppDimens.md),
                              Text(
                                'Masukkan PIN Keamanan',
                                textAlign: TextAlign.center,
                                style: AppStyles.heading2.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: AppDimens.xs),
                              Text(
                                'Verifikasi identitas untuk membuka Cuan Track',
                                textAlign: TextAlign.center,
                                style: AppStyles.caption.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: AppDimens.lg),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(_pinLength, (index) {
                                  final isActive = index < _pin.length;
                                  return AnimatedContainer(
                                    duration: AppDimens.durationFast,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: AppDimens.sm,
                                    ),
                                    width: 54,
                                    height: 58,
                                    decoration: BoxDecoration(
                                      color: _isLockedOut
                                          ? AppColors.negativeTint
                                          : isActive
                                          ? AppColors.emeraldTint
                                          : AppColors.surfaceCard,
                                      borderRadius: BorderRadius.circular(
                                        AppDimens.radiusM,
                                      ),
                                      border: Border.all(
                                        color: _isLockedOut
                                            ? AppColors.negative.withValues(
                                                alpha: 0.5,
                                              )
                                            : isActive
                                            ? AppColors.primary
                                            : AppColors.hairlineStrong,
                                        width: isActive ? 1.5 : 1,
                                      ),
                                      boxShadow: isActive
                                          ? [
                                              BoxShadow(
                                                color: AppColors.primary
                                                    .withValues(alpha: 0.25),
                                                blurRadius: 12,
                                                spreadRadius: -2,
                                              ),
                                            ]
                                          : [],
                                    ),
                                    child: Center(
                                      child: AnimatedContainer(
                                        duration: AppDimens.durationFast,
                                        width: isActive ? 12 : 8,
                                        height: isActive ? 12 : 8,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: _isLockedOut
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
                              if (_isLockedOut) ...[
                                const SizedBox(height: AppDimens.md),
                                FintechCard(
                                  color: AppColors.negativeTint,
                                  borderColor: AppColors.negative.withValues(
                                    alpha: 0.4,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppDimens.md,
                                    vertical: AppDimens.s12,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.lock_clock_outlined,
                                        color: AppColors.negative,
                                        size: 18,
                                      ),
                                      const SizedBox(width: AppDimens.sm),
                                      Expanded(
                                        child: Text(
                                          'Terlalu banyak percobaan salah. Coba lagi dalam ${_formatCooldown(widget.cooldownRemaining!)}.',
                                          style: AppStyles.caption.copyWith(
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ] else if (widget.errorMessage != null &&
                                  widget.errorMessage!.isNotEmpty) ...[
                                const SizedBox(height: AppDimens.md),
                                FintechCard(
                                  color: AppColors.negativeTint,
                                  borderColor: AppColors.negative.withValues(
                                    alpha: 0.35,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppDimens.md,
                                    vertical: AppDimens.s12,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.error_outline_rounded,
                                        color: AppColors.negative,
                                        size: 18,
                                      ),
                                      const SizedBox(width: AppDimens.sm),
                                      Expanded(
                                        child: Text(
                                          widget.errorMessage!,
                                          style: AppStyles.caption.copyWith(
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: AppDimens.lg),
                          Opacity(
                            opacity: _inputDisabled ? 0.45 : 1.0,
                            child: ConstrainedBox(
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
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      _buildBiometricButton(),
                                      _buildNumButton(0),
                                      _buildDeleteButton(),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: AppDimens.lg),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton(
                                onPressed: widget.onForgotPin,
                                child: Text(
                                  'Lupa PIN?',
                                  style: AppStyles.caption.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              FintechStatusBadge(
                                label: 'Terenkripsi AES-256',
                                color: AppColors.primary,
                                icon: Icons.verified_user_outlined,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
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
    final letters = _getLetters(number);
    return Material(
      color: AppColors.surfaceCard,
      shape: CircleBorder(
        side: BorderSide(color: AppColors.hairline, width: 1),
      ),
      child: InkWell(
        onTap: _inputDisabled ? null : () => _onNumberPressed(number),
        customBorder: const CircleBorder(),
        splashColor: AppColors.emeraldTint,
        child: SizedBox(
          width: 68,
          height: 68,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  number.toString(),
                  style: AppStyles.figureLarge.copyWith(
                    fontSize: 22,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (letters.isNotEmpty)
                  Text(
                    letters,
                    style: AppStyles.caption.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBiometricButton() {
    if (!widget.showBiometric) return const SizedBox(width: 68, height: 68);
    return Material(
      color: AppColors.emeraldTint,
      shape: CircleBorder(
        side: BorderSide(color: AppColors.emeraldBorder, width: 1),
      ),
      child: InkWell(
        onTap: _inputDisabled ? null : widget.onBiometricPressed,
        customBorder: const CircleBorder(),
        splashColor: AppColors.emeraldTint,
        child: SizedBox(
          width: 68,
          height: 68,
          child: Center(
            child: Icon(
              Icons.fingerprint_rounded,
              color: AppColors.primary,
              size: 28,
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
        onTap: _inputDisabled ? null : _onDeletePressed,
        customBorder: const CircleBorder(),
        splashColor: AppColors.emeraldTint,
        child: SizedBox(
          width: 68,
          height: 68,
          child: Center(
            child: Icon(
              Icons.backspace_outlined,
              color: AppColors.textPrimary,
              size: 22,
            ),
          ),
        ),
      ),
    );
  }

  String _getLetters(int number) {
    switch (number) {
      case 2:
        return 'ABC';
      case 3:
        return 'DEF';
      case 4:
        return 'GHI';
      case 5:
        return 'JKL';
      case 6:
        return 'MNO';
      case 7:
        return 'PQRS';
      case 8:
        return 'TUV';
      case 9:
        return 'WXYZ';
      default:
        return '';
    }
  }
}
