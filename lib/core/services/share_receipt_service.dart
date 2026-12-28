import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Listens for receipt images shared to Cuan Track from external apps
/// (e.g., SeaBank, BCA, GoPay, DANA, Gallery) via Android ACTION_SEND.
class ShareReceiptService {
  ShareReceiptService._() {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  static final ShareReceiptService instance = ShareReceiptService._();

  static const MethodChannel _channel = MethodChannel(
    'com.fanes.cuan_track/share_intent',
  );

  final StreamController<String> _sharedImageController =
      StreamController<String>.broadcast();

  Stream<String> get onSharedImagePath => _sharedImageController.stream;

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onSharedImage') {
      final path = call.arguments as String?;
      if (path != null && path.isNotEmpty) {
        _sharedImageController.add(path);
      }
    }
  }

  /// Checks if the app was launched via sharing an image (cold start).
  Future<String?> consumeInitialSharedImage() async {
    try {
      final path = await _channel.invokeMethod<String>('getInitialSharedImage');
      if (path != null && path.isNotEmpty) {
        return path;
      }
    } catch (e) {
      debugPrint('ShareReceiptService.consumeInitialSharedImage error: $e');
    }
    return null;
  }
}
