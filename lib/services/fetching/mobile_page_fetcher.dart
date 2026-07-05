import 'package:flutter_scrapper/mobile_scraper.dart';

import 'page_fetcher.dart';

/// Mobile (Android/iOS) [PageFetcher] backed by `flutter_scrapper`, which does
/// on-device HTML fetching. This is the original scraping backend, now behind
/// the [PageFetcher] interface.
class MobilePageFetcher implements PageFetcher {
  const MobilePageFetcher({this.timeout = const Duration(seconds: 20)});

  final Duration timeout;

  @override
  Future<FetchedPage> fetch(String url) async {
    final scraper = MobileScraper(
      url: url,
      config: ScraperConfig(timeout: timeout),
    );
    try {
      await scraper.load();
      final raw = scraper.rawHtml ?? '';
      return FetchedPage(url: url, rawHtml: raw);
    } catch (e) {
      throw _mapError(e);
    } finally {
      scraper.dispose();
    }
  }

  PageFetchException _mapError(Object e) {
    final s = e.toString();
    if (s.contains('UnsupportedPlatform')) {
      return PageFetchException(
        'flutter_scrapper only runs on Android and iOS devices.',
        kind: PageFetchErrorKind.unsupportedPlatform,
      );
    }
    if (s.contains('Timeout')) {
      return PageFetchException('The request timed out.',
          kind: PageFetchErrorKind.timeout);
    }
    if (s.contains('Socket') ||
        s.contains('Network') ||
        s.contains('Failed host lookup')) {
      return PageFetchException('Could not reach the website.',
          kind: PageFetchErrorKind.network);
    }
    return PageFetchException('Scraping failed: $s');
  }
}

