import 'package:flutter/foundation.dart';

import 'http_page_fetcher.dart';
import 'mobile_page_fetcher.dart';
import 'page_fetcher.dart';

/// Picks the right [PageFetcher] for the current platform.
///
/// * **Android / iOS** → [MobilePageFetcher] (`flutter_scrapper`, on-device).
/// * **Windows / macOS / Linux / web** → [HttpPageFetcher] (plain `http`),
///   because `flutter_scrapper` is mobile-only.
PageFetcher createPageFetcher() {
  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
    case TargetPlatform.iOS:
      return const MobilePageFetcher();
    case TargetPlatform.macOS:
    case TargetPlatform.windows:
    case TargetPlatform.linux:
    case TargetPlatform.fuchsia:
      return HttpPageFetcher();
  }
}

