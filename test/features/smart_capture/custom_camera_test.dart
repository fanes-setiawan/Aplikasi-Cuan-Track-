import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:permission_handler/permission_handler.dart';

import 'package:cuan_track/features/smart_capture/domain/services/document_cropper_service.dart';
import 'package:cuan_track/features/smart_capture/domain/services/image_quality_checker.dart';
import 'package:cuan_track/features/smart_capture/domain/services/temp_file_cleaner.dart';
import 'package:cuan_track/features/smart_capture/presentation/pages/receipt_camera_screen.dart';

Uint8List _encodeSolidImage(int w, int h, int r, int g, int b) {
  final image = img.Image(width: w, height: h);
  img.fill(image, color: img.ColorRgb8(r, g, b));
  return Uint8List.fromList(img.encodePng(image));
}

Uint8List _encodeSharpReceiptLikeImage(int w, int h) {
  final image = img.Image(width: w, height: h);
  img.fill(image, color: img.ColorRgb8(242, 242, 242));
  // Draw crisp alternating dark text-like stripes to create high edge sharpness
  for (int y = 20; y < h - 20; y += 12) {
    for (int x = 24; x < w - 24; x++) {
      if ((x ~/ 6) % 2 == 0) {
        image.setPixelRgb(x, y, 25, 25, 25);
        image.setPixelRgb(x, y + 1, 25, 25, 25);
        image.setPixelRgb(x, y + 2, 25, 25, 25);
      }
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Phase 3 — ImageQualityChecker, DocumentCropper & TempFileCleaner', () {
    test(
      'detects dark image, blurry uniform image, and sharp crisp receipt',
      () async {
        const checker = ImageQualityChecker();

        final darkReport = await checker.evaluateBytes(
          _encodeSolidImage(240, 320, 12, 12, 12),
        );
        expect(darkReport.isTooDark, isTrue);
        expect(darkReport.isAcceptable, isFalse);
        expect(darkReport.warningMessage, isNotNull);

        final blurryReport = await checker.evaluateBytes(
          _encodeSolidImage(240, 320, 200, 200, 200),
        );
        expect(blurryReport.isTooDark, isFalse);
        expect(blurryReport.isBlurry, isTrue);
        expect(blurryReport.isAcceptable, isFalse);

        final sharpReport = await checker.evaluateBytes(
          _encodeSharpReceiptLikeImage(260, 360),
        );
        expect(sharpReport.isTooDark, isFalse);
        expect(sharpReport.isBlurry, isFalse);
        expect(sharpReport.isAcceptable, isTrue);
        expect(sharpReport.warningMessage, isNull);
      },
    );

    test('DocumentCropperService crops to guide proportions cleanly', () async {
      final tempDir = await Directory.systemTemp.createTemp('cuan_crop_test_');
      addTearDown(() => tempDir.delete(recursive: true));

      final srcFile = File('${tempDir.path}/camera_receipt_1.png');
      await srcFile.writeAsBytes(_encodeSharpReceiptLikeImage(400, 600));

      const cropper = DocumentCropperService();
      final croppedPath = await cropper.cropToGuide(
        sourcePath: srcFile.path,
        outputDirectory: tempDir,
      );

      expect(croppedPath, isNot(equals(srcFile.path)));
      expect(File(croppedPath).existsSync(), isTrue);
      final decoded = img.decodeImage(await File(croppedPath).readAsBytes());
      expect(decoded, isNotNull);
      expect(decoded!.width, lessThan(400));
      expect(decoded.height, lessThan(600));
    });

    test(
      'TempFileCleaner deletes only managed temp files and ignores user files',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'cuan_clean_test_',
        );
        addTearDown(() => tempDir.delete(recursive: true));

        final managed = File('${tempDir.path}/shared_receipt_12345.jpg')
          ..writeAsBytesSync([1, 2, 3]);
        final userPhoto = File('${tempDir.path}/family_vacation.jpg')
          ..writeAsBytesSync([4, 5, 6]);

        final deletedManaged = await TempFileCleaner.deleteIfManaged(
          managed.path,
          allowedTempRoots: [tempDir.path],
        );
        final deletedUser = await TempFileCleaner.deleteIfManaged(
          userPhoto.path,
          allowedTempRoots: [tempDir.path],
        );

        expect(deletedManaged, isTrue);
        expect(managed.existsSync(), isFalse);
        expect(deletedUser, isFalse);
        expect(userPhoto.existsSync(), isTrue);
      },
    );
  });

  group('Phase 3 — ReceiptCameraScreen Widget Tests', () {
    Widget wrap(Widget child) {
      return ScreenUtilInit(
        designSize: const Size(412, 917),
        builder: (_, _) => MaterialApp(home: child),
      );
    }

    testWidgets(
      'shows camera permission fallback with gallery option when denied',
      (tester) async {
        String? returnedPath;

        await tester.pumpWidget(
          wrap(
            Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      returnedPath = await Navigator.push<String>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ReceiptCameraScreen(
                            permissionRequesterOverride: () async =>
                                PermissionStatus.denied,
                            galleryPickerOverride: () async =>
                                '/tmp/picked_gallery.jpg',
                          ),
                        ),
                      );
                    },
                    child: const Text('Open Camera'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Camera'));
        await tester.pumpAndSettle();

        expect(find.text('Izin Kamera Diperlukan'), findsOneWidget);
        expect(
          find.byKey(const Key('camera_gallery_fallback_button')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('camera_gallery_fallback_button')),
        );
        await tester.pumpAndSettle();

        expect(returnedPath, '/tmp/picked_gallery.jpg');
      },
    );

    testWidgets(
      'live camera captures photo, warns on dark/blurry photo, cleans up on retake, and returns confirmed sharp photo',
      (tester) async {
        final tempDir = Directory.systemTemp.createTempSync('cuan_cam_ui_');
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        final darkFile = File('${tempDir.path}/camera_receipt_dark.png')
          ..writeAsBytesSync(_encodeSolidImage(240, 320, 10, 10, 10));
        final sharpFile = File('${tempDir.path}/camera_receipt_sharp.png')
          ..writeAsBytesSync(_encodeSharpReceiptLikeImage(260, 360));

        int captureCount = 0;
        String? returnedPath;

        await tester.pumpWidget(
          wrap(
            Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      returnedPath = await Navigator.push<String>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ReceiptCameraScreen(
                            permissionRequesterOverride: () async =>
                                PermissionStatus.granted,
                            previewBuilderOverride: (_) => Container(
                              color: Colors.blueGrey.shade900,
                              alignment: Alignment.center,
                              child: const Text('MOCK_PREVIEW'),
                            ),
                            captureOverride: () async {
                              captureCount++;
                              return captureCount == 1
                                  ? darkFile.path
                                  : sharpFile.path;
                            },
                            qualityCheckerOverride: _FakeQualityChecker(
                              darkPath: darkFile.path,
                            ),
                            cropperOverride: _NoOpCropper(),
                          ),
                        ),
                      );
                    },
                    child: const Text('Open Camera'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Camera'));
        await tester.pumpAndSettle();

        // Tap preview -> shows focus indicator
        await tester.tapAt(const Offset(200, 300));
        await tester.pump();
        expect(find.byKey(const Key('camera_focus_indicator')), findsOneWidget);

        // Toggle flash
        await tester.tap(find.byKey(const Key('camera_flash_button')));
        await tester.pump();

        // First capture (dark) -> shows quality warning
        await tester.tap(find.byKey(const Key('camera_capture_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          find.byKey(const Key('camera_quality_warning_banner')),
          findsOneWidget,
        );
        expect(find.text('Tetap Gunakan'), findsOneWidget);

        // Tap Ambil Ulang -> returns to live preview and deletes discarded temp file
        await tester.tap(find.byKey(const Key('camera_retake_button')));
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(darkFile.existsSync(), isFalse);

        // Second capture (sharp) -> quality OK banner + Gunakan Foto
        await tester.tap(find.byKey(const Key('camera_capture_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          find.byKey(const Key('camera_quality_ok_banner')),
          findsOneWidget,
        );
        expect(find.text('Gunakan Foto'), findsOneWidget);

        await tester.tap(find.byKey(const Key('camera_use_photo_button')));
        await tester.pumpAndSettle();

        expect(returnedPath, sharpFile.path);
      },
    );
  });
}

class _FakeQualityChecker extends ImageQualityChecker {
  final String darkPath;
  const _FakeQualityChecker({required this.darkPath});

  @override
  Future<ImageQualityReport> evaluateFile(String imagePath) async {
    if (imagePath == darkPath) {
      return const ImageQualityReport(
        brightness: 10,
        sharpness: 2,
        isTooDark: true,
        isBlurry: true,
        warningMessage: 'Foto terlalu gelap dan kurang fokus.',
      );
    }
    return const ImageQualityReport(
      brightness: 195,
      sharpness: 64,
      isTooDark: false,
      isBlurry: false,
    );
  }
}

class _NoOpCropper extends DocumentCropperService {
  @override
  Future<String> cropToGuide({
    required String sourcePath,
    Rect guideFraction = DocumentCropperService.defaultGuideFraction,
    Directory? outputDirectory,
  }) async {
    return sourcePath;
  }
}
