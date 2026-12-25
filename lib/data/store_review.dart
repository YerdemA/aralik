import 'package:flutter/services.dart';

/// Asks the store for its own rating dialog: Play's in-app review on
/// Android, StoreKit's on iOS (MainActivity.kt, AppDelegate.swift). The
/// store decides whether it appears and does not say; never throws.
/// When to ask is in core/review_policy.dart.
Future<void> requestStoreReview() async {
  try {
    await _channel.invokeMethod<void>('requestReview');
  } on Object {
    // no store on this device
  }
}

const _channel = MethodChannel('com.yerdema.kabaca/store');
