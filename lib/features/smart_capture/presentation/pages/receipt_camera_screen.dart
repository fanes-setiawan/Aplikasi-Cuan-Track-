import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/cuan_flow_logo.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../domain/services/document_cropper_service.dart';
import '../../domain/services/image_quality_checker.dart';
import '../../domain/services/temp_file_cleaner.dart';
import '../widgets/document_guide_overlay.dart';

enum _CameraScreenState {
  initializing,
  permissionDenied,
  unavailable,
  livePreview,
  reviewingCapture,
}

/// Full-screen custom receipt camera for Cuan Track.
///
/// Opens directly into live camera preview with a document framing guide,
/// flash toggle, tap-to-focus indicator, quality verification (blur/dark),
/// conservative guide auto-crop, photo preview, and gallery fallback.
///
/// Returns the confirmed image path via `Navigator.pop(context, path)` or `null`
/// when cancelled. Never saves transactions automatically.
class ReceiptCameraScreen extends StatefulWidget {
  final Future<PermissionStatus> Function()? permissionRequesterOverride;
  final WidgetBuilder? previewBuilderOverride;
  final Future<String?> Function()? captureOverride;
  final Future<String?> Function()? galleryPickerOverride;
  final ImageQualityChecker? qualityCheckerOverride;
  final DocumentCropperService? cropperOverride;

  const ReceiptCameraScreen({
    super.key,
    this.permissionRequesterOverride,
    this.previewBuilderOverride,
    this.captureOverride,
    this.galleryPickerOverride,
    this.qualityCheckerOverride,
    this.cropperOverride,
  });

  static Future<String?> open(BuildContext context) {
    return Navigator.push<String>(
      context,
      AppMotion.route(const ReceiptCameraScreen()),
    );
  }

  @override
  State<ReceiptCameraScreen> createState() => _ReceiptCameraScreenState();
}

class _ReceiptCameraScreenState extends State<ReceiptCameraScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  _CameraScreenState _state = _CameraScreenState.initializing;
  bool _isPermanentlyDenied = false;
  bool _isCapturing = false;
  bool _isEvaluating = false;
  FlashMode _flashMode = FlashMode.off;
  String? _errorDetail;

  Offset? _focusPoint;
  bool _showFocusRing = false;
  Timer? _focusHideTimer;

  String? _rawCapturedPath;
  String? _previewPath;
  ImageQualityReport? _qualityReport;
  bool _confirmedReturn = false;

  ImageQualityChecker get _qualityChecker =>
      widget.qualityCheckerOverride ?? const ImageQualityChecker();
  DocumentCropperService get _cropper =>
      widget.cropperOverride ?? const DocumentCropperService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeCameraFlow();
  }

  @override
  void dispose() {
    _focusHideTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    if (!_confirmedReturn) {
      TempFileCleaner.deleteIfManaged(_rawCapturedPath);
      TempFileCleaner.deleteIfManaged(_previewPath);
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.previewBuilderOverride != null) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      final controller = _controller;
      if (controller != null) {
        _controller = null;
        controller.dispose();
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_state == _CameraScreenState.livePreview &&
          (_controller == null || !_controller!.value.isInitialized)) {
        _initializeCameraFlow();
      }
    }
  }

  Future<void> _initializeCameraFlow() async {
    if (!mounted) return;
    setState(() {
      _state = _CameraScreenState.initializing;
      _errorDetail = null;
    });

    final PermissionStatus status = widget.permissionRequesterOverride != null
        ? await widget.permissionRequesterOverride!()
        : await Permission.camera.request();

    if (!mounted) return;
    if (!status.isGranted) {
      setState(() {
        _isPermanentlyDenied = status.isPermanentlyDenied;
        _state = _CameraScreenState.permissionDenied;
      });
      return;
    }

    if (widget.previewBuilderOverride != null) {
      setState(() => _state = _CameraScreenState.livePreview);
      return;
    }

    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _errorDetail = 'Perangkat tidak memiliki kamera yang tersedia.';
          _state = _CameraScreenState.unavailable;
        });
        return;
      }

      final backCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        backCamera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      try {
        await controller.setFlashMode(_flashMode);
      } catch (_) {
        // Some cameras do not support flash controls.
      }
      try {
        await controller.setFocusMode(FocusMode.auto);
      } catch (_) {
        // Safe fallback when manual focus mode is unsupported.
      }

      if (!mounted) {
        await controller.dispose();
        return;
      }

      _controller = controller;
      setState(() => _state = _CameraScreenState.livePreview);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorDetail =
            'Kamera tidak dapat dibuka saat ini. Anda tetap bisa memilih foto dari galeri.';
        _state = _CameraScreenState.unavailable;
      });
    }
  }

  Future<void> _toggleFlash() async {
    final nextMode = switch (_flashMode) {
      FlashMode.off => FlashMode.auto,
      FlashMode.auto => FlashMode.torch,
      _ => FlashMode.off,
    };
    setState(() => _flashMode = nextMode);
    try {
      await _controller?.setFlashMode(nextMode);
    } catch (_) {
      // Ignore unsupported flash modes gracefully.
    }
  }

  Future<void> _handleTapToFocus(
    TapUpDetails details,
    BoxConstraints constraints,
  ) async {
    final local = details.localPosition;
    setState(() {
      _focusPoint = local;
      _showFocusRing = true;
    });
    _focusHideTimer?.cancel();
    _focusHideTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _showFocusRing = false);
    });

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) return;

    final normalized = Offset(
      (local.dx / constraints.maxWidth).clamp(0.0, 1.0),
      (local.dy / constraints.maxHeight).clamp(0.0, 1.0),
    );
    try {
      await controller.setFocusPoint(normalized);
      await controller.setExposurePoint(normalized);
    } catch (_) {
      // Ignore if device camera does not support point focus/exposure.
    }
  }

  Future<void> _capturePhoto() async {
    if (_isCapturing || _isEvaluating) return;
    setState(() => _isCapturing = true);
    HapticFeedback.mediumImpact();

    try {
      String? capturedPath;
      if (widget.captureOverride != null) {
        capturedPath = await widget.captureOverride!();
      } else {
        final controller = _controller;
        if (controller == null || !controller.value.isInitialized) return;
        final xfile = await controller.takePicture();
        capturedPath = xfile.path;
      }

      if (capturedPath == null || capturedPath.isEmpty || !mounted) {
        setState(() => _isCapturing = false);
        return;
      }

      setState(() {
        _isCapturing = false;
        _isEvaluating = true;
        _rawCapturedPath = capturedPath;
      });

      // Turn off torch after capture for battery & comfort
      if (_flashMode == FlashMode.torch) {
        try {
          await _controller?.setFlashMode(FlashMode.off);
        } catch (_) {}
      }

      final croppedPath = await _cropper.cropToGuide(sourcePath: capturedPath);
      final report = await _qualityChecker.evaluateFile(croppedPath);

      if (!mounted) {
        await TempFileCleaner.deleteIfManaged(capturedPath);
        if (croppedPath != capturedPath) {
          await TempFileCleaner.deleteIfManaged(croppedPath);
        }
        return;
      }

      // Clean raw camera file if a separate cropped file was created
      if (croppedPath != capturedPath) {
        await TempFileCleaner.deleteIfManaged(capturedPath);
        _rawCapturedPath = null;
      }

      setState(() {
        _previewPath = croppedPath;
        _qualityReport = report;
        _isEvaluating = false;
        _state = _CameraScreenState.reviewingCapture;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isCapturing = false;
        _isEvaluating = false;
      });
    }
  }

  Future<void> _retakePhoto() async {
    final oldRaw = _rawCapturedPath;
    final oldPreview = _previewPath;
    final needsReinit =
        widget.previewBuilderOverride == null &&
        (_controller == null || !_controller!.value.isInitialized);
    setState(() {
      _rawCapturedPath = null;
      _previewPath = null;
      _qualityReport = null;
      _state = needsReinit
          ? _CameraScreenState.initializing
          : _CameraScreenState.livePreview;
    });
    await TempFileCleaner.deleteIfManaged(oldRaw);
    await TempFileCleaner.deleteIfManaged(oldPreview);
    if (needsReinit) {
      await _initializeCameraFlow();
      return;
    }
    if (_flashMode == FlashMode.torch) {
      try {
        await _controller?.setFlashMode(FlashMode.torch);
      } catch (_) {}
    }
  }

  void _confirmPhoto() {
    final path = _previewPath;
    if (path == null || path.isEmpty) return;
    _confirmedReturn = true;
    Navigator.pop(context, path);
  }

  Future<void> _pickFromGalleryFallback() async {
    String? selectedPath;
    if (widget.galleryPickerOverride != null) {
      selectedPath = await widget.galleryPickerOverride!();
    } else {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
      );
      selectedPath = result?.files.single.path;
    }

    if (selectedPath != null && selectedPath.isNotEmpty && mounted) {
      _confirmedReturn = true;
      Navigator.pop(context, selectedPath);
    }
  }

  IconData get _flashIcon => switch (_flashMode) {
    FlashMode.off => Icons.flash_off_rounded,
    FlashMode.auto => Icons.flash_auto_rounded,
    _ => Icons.flash_on_rounded,
  };

  String get _flashLabel => switch (_flashMode) {
    FlashMode.off => 'Flash Mati',
    FlashMode.auto => 'Flash Otomatis',
    _ => 'Flash Nyala',
  };

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.black,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: switch (_state) {
          _CameraScreenState.initializing => _buildLoadingState(),
          _CameraScreenState.permissionDenied => _buildFallbackState(
            icon: Icons.camera_alt_outlined,
            title: 'Izin Kamera Diperlukan',
            subtitle: _isPermanentlyDenied
                ? 'Aktifkan izin kamera di Pengaturan perangkat untuk memindai struk langsung, atau pilih foto dari galeri.'
                : 'Berikan izin kamera agar Cuan Track dapat memindai struk belanja secara langsung.',
            primaryLabel: _isPermanentlyDenied
                ? 'Buka Pengaturan'
                : 'Izinkan Kamera',
            onPrimary: () async {
              if (_isPermanentlyDenied) {
                await openAppSettings();
              } else {
                await _initializeCameraFlow();
              }
            },
          ),
          _CameraScreenState.unavailable => _buildFallbackState(
            icon: Icons.no_photography_outlined,
            title: 'Kamera Tidak Tersedia',
            subtitle:
                _errorDetail ??
                'Kamera tidak dapat diakses saat ini. Anda dapat memilih gambar struk dari galeri.',
            primaryLabel: 'Coba Lagi',
            onPrimary: _initializeCameraFlow,
          ),
          _CameraScreenState.livePreview => _buildLiveCameraState(),
          _CameraScreenState.reviewingCapture => _buildReviewCaptureState(),
        },
      ),
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CuanFlowLogo(size: 52, variant: CuanFlowLogoVariant.darkSurface),
          SizedBox(height: AppDimens.md),
          CircularProgressIndicator(
            color: CuanFlowColors.mint,
            strokeWidth: 2.5,
          ),
          SizedBox(height: AppDimens.s12),
          Text(
            'Menyiapkan kamera...',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackState({
    required IconData icon,
    required String title,
    required String subtitle,
    required String primaryLabel,
    required VoidCallback onPrimary,
  }) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppDimens.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                key: const Key('camera_close_button'),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
            const Spacer(),
            Center(
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: CuanFlowColors.emerald.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: CuanFlowColors.mint.withValues(alpha: 0.4),
                  ),
                ),
                child: Icon(icon, color: CuanFlowColors.mint, size: 34),
              ),
            ),
            const SizedBox(height: AppDimens.lg),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppStyles.heading2.copyWith(color: Colors.white),
            ),
            const SizedBox(height: AppDimens.sm),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: AppStyles.bodyTextSecondary.copyWith(
                color: Colors.white70,
                height: 1.45,
              ),
            ),
            const Spacer(),
            CustomButton(
              key: const Key('camera_fallback_primary_button'),
              text: primaryLabel,
              usePill: true,
              gradient: const LinearGradient(
                colors: [CuanFlowColors.emerald, CuanFlowColors.brightEmerald],
              ),
              onPressed: onPrimary,
            ),
            const SizedBox(height: AppDimens.s12),
            OutlinedButton.icon(
              key: const Key('camera_gallery_fallback_button'),
              onPressed: _pickFromGalleryFallback,
              icon: const Icon(
                Icons.photo_library_outlined,
                color: Colors.white,
                size: 18,
              ),
              label: const Text(
                'Pilih dari Galeri',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveCameraState() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          fit: StackFit.expand,
          children: [
            // Full-screen camera preview + tap-to-focus surface
            GestureDetector(
              key: const Key('camera_preview_surface'),
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) => _handleTapToFocus(details, constraints),
              child: widget.previewBuilderOverride != null
                  ? widget.previewBuilderOverride!(context)
                  : _buildFittedCameraPreview(),
            ),

            // Document framing guide + tap-to-focus reticle
            IgnorePointer(
              child: DocumentGuideOverlay(
                focusPoint: _focusPoint,
                showFocusRing: _showFocusRing,
              ),
            ),

            // Top bar: Close, Scan Struk badge, Flash toggle
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.md,
                  vertical: AppDimens.sm,
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildCircleActionButton(
                          key: const Key('camera_close_button'),
                          icon: Icons.close_rounded,
                          tooltip: 'Tutup',
                          onTap: () => Navigator.pop(context),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CuanFlowLogo(
                                size: 16,
                                variant: CuanFlowLogoVariant.darkSurface,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Scan Struk',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _buildCircleActionButton(
                          key: const Key('camera_flash_button'),
                          icon: _flashIcon,
                          tooltip: _flashLabel,
                          isActive: _flashMode != FlashMode.off,
                          onTap: _toggleFlash,
                        ),
                      ],
                    ),
                    const Spacer(),
                    // Bottom controls: Gallery fallback | Capture Shutter | Balance spacer
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppDimens.md),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _buildSecondaryControl(
                            key: const Key('camera_gallery_button'),
                            icon: Icons.photo_library_outlined,
                            label: 'Galeri',
                            onTap: _pickFromGalleryFallback,
                          ),
                          GestureDetector(
                            key: const Key('camera_capture_button'),
                            onTap: (_isCapturing || _isEvaluating)
                                ? null
                                : _capturePhoto,
                            child: Container(
                              width: 78,
                              height: 78,
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: CuanFlowColors.mint,
                                  width: 3.5,
                                ),
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: (_isCapturing || _isEvaluating)
                                      ? Colors.white54
                                      : Colors.white,
                                ),
                                child: (_isCapturing || _isEvaluating)
                                    ? const Padding(
                                        padding: EdgeInsets.all(18),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: CuanFlowColors.emerald,
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                          ),
                          const SizedBox(width: 56),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (_isEvaluating)
              Container(
                color: Colors.black.withValues(alpha: 0.55),
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(
                        color: CuanFlowColors.mint,
                        strokeWidth: 2.5,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Memeriksa kualitas foto...',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildFittedCameraPreview() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox.shrink();
    }
    return FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: controller.value.previewSize?.height ?? 1080,
        height: controller.value.previewSize?.width ?? 1920,
        child: CameraPreview(controller),
      ),
    );
  }

  Widget _buildReviewCaptureState() {
    final report = _qualityReport;
    final hasWarning = report != null && !report.isAcceptable;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimens.md,
              vertical: AppDimens.sm,
            ),
            child: Row(
              children: [
                _buildCircleActionButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  tooltip: 'Ambil Ulang',
                  onTap: _retakePhoto,
                ),
                const SizedBox(width: AppDimens.s12),
                Expanded(
                  child: Text(
                    'Pratinjau Foto Struk',
                    style: AppStyles.heading3.copyWith(color: Colors.white),
                  ),
                ),
                _buildCircleActionButton(
                  icon: Icons.close_rounded,
                  tooltip: 'Tutup',
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.md,
                vertical: AppDimens.sm,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppDimens.radiusXL),
                child: Container(
                  color: const Color(0xFF111315),
                  child:
                      _previewPath != null && File(_previewPath!).existsSync()
                      ? Image.file(
                          File(_previewPath!),
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(
                              Icons.receipt_long_rounded,
                              color: Colors.white54,
                              size: 64,
                            ),
                          ),
                        )
                      : const Center(
                          child: Icon(
                            Icons.receipt_long_rounded,
                            color: Colors.white54,
                            size: 64,
                          ),
                        ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimens.md,
              AppDimens.sm,
              AppDimens.md,
              AppDimens.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (hasWarning)
                  Container(
                    key: const Key('camera_quality_warning_banner'),
                    padding: const EdgeInsets.all(AppDimens.s12),
                    margin: const EdgeInsets.only(bottom: AppDimens.s12),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(AppDimens.radiusL),
                      border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: AppColors.warning,
                          size: 20,
                        ),
                        const SizedBox(width: AppDimens.sm),
                        Expanded(
                          child: Text(
                            report.warningMessage ??
                                'Kualitas foto kurang jelas. Disarankan ambil ulang.',
                            style: AppStyles.caption.copyWith(
                              color: Colors.white,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    key: const Key('camera_quality_ok_banner'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimens.s12,
                      vertical: 8,
                    ),
                    margin: const EdgeInsets.only(bottom: AppDimens.s12),
                    decoration: BoxDecoration(
                      color: CuanFlowColors.emerald.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(AppDimens.radiusL),
                      border: Border.all(
                        color: CuanFlowColors.mint.withValues(alpha: 0.45),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          color: CuanFlowColors.mint,
                          size: 18,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Kualitas foto baik dan siap dibaca AI.',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('camera_retake_button'),
                        onPressed: _retakePhoto,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          side: BorderSide(
                            color: hasWarning
                                ? AppColors.warning
                                : Colors.white.withValues(alpha: 0.35),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppDimens.radiusPill,
                            ),
                          ),
                        ),
                        child: const Text(
                          'Ambil Ulang',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppDimens.s12),
                    Expanded(
                      child: ElevatedButton(
                        key: const Key('camera_use_photo_button'),
                        onPressed: _confirmPhoto,
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          backgroundColor: hasWarning
                              ? Colors.white24
                              : CuanFlowColors.emerald,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppDimens.radiusPill,
                            ),
                          ),
                        ),
                        child: Text(
                          hasWarning ? 'Tetap Gunakan' : 'Gunakan Foto',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircleActionButton({
    Key? key,
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: isActive
            ? CuanFlowColors.emerald.withValues(alpha: 0.85)
            : Colors.black.withValues(alpha: 0.55),
        shape: const CircleBorder(),
        child: InkWell(
          key: key,
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      ),
    );
  }

  Widget _buildSecondaryControl({
    Key? key,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDimens.radiusM),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
