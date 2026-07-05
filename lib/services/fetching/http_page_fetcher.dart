import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'page_fetcher.dart';

/// Desktop / any-platform [PageFetcher] backed by the plain `http` package.
///
/// `flutter_scrapper` throws `UnsupportedPlatformException` on Windows/macOS,
/// so on those platforms the agent uses this fetcher: a simple GET with a
/// browser-like `User-Agent`, decoded as UTF-8. It handles the static-HTML
/// sites the metal-trade prospects use (server-rendered listings, offer and
/// contact pages); JS-only SPAs are out of scope for this lightweight path.
class HttpPageFetcher implements PageFetcher {
  HttpPageFetcher({
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
    this.maxRedirects = 5,
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;
  final int maxRedirects;

  static const _userAgent =
      'Mozilla/5.0 (compatible; StanHandelLeadFinder/1.0; +https://stanhandel.pl)';

  @override
  Future<FetchedPage> fetch(String url) async {
    try {
      final response = await _client.get(
        Uri.parse(url),
        headers: const {
          'User-Agent': _userAgent,
          'Accept': 'text/html,application/xhtml+xml',
          'Accept-Language': 'pl,en;q=0.8',
        },
      ).timeout(timeout);

      if (response.statusCode >= 400) {
        throw PageFetchException(
          'Server returned HTTP ${response.statusCode}.',
          kind: PageFetchErrorKind.http,
        );
      }
      // `http` follows redirects by default and decodes the body as UTF-8.
      return FetchedPage(url: url, rawHtml: response.body);
    } on TimeoutException {
      throw PageFetchException('The request timed out.',
          kind: PageFetchErrorKind.timeout);
    } on SocketException catch (e) {
      throw PageFetchException('Could not reach the website (${e.message}).',
          kind: PageFetchErrorKind.network);
    } on http.ClientException catch (e) {
      throw PageFetchException('Network error: ${e.message}.',
          kind: PageFetchErrorKind.network);
    }
  }
}

