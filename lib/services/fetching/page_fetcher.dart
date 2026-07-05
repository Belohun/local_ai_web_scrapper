import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

/// A page that has been fetched from the web, in a **platform-agnostic** form.
///
/// The agent only ever needs the raw HTML plus a couple of derived views
/// (title, plain text, parsed document). Centralising the parsing here means
/// [ScraperAgent] no longer depends on any one scraping backend, so the same
/// crawl logic runs on mobile (`flutter_scrapper`) and desktop (plain `http`).
class FetchedPage {
  FetchedPage({required this.url, required this.rawHtml});

  /// The (final) URL the content was fetched from.
  final String url;

  /// The unparsed HTML source.
  final String rawHtml;

  dom.Document? _doc;
  bool _parsed = false;

  /// The parsed DOM (lazily, once), or `null` if the HTML could not be parsed.
  dom.Document? get document {
    if (!_parsed) {
      _parsed = true;
      try {
        _doc = html_parser.parse(rawHtml);
      } catch (_) {
        _doc = null;
      }
    }
    return _doc;
  }

  /// The page `<title>`, cleaned of surrounding whitespace.
  String get title {
    final el = document?.querySelector('title');
    return (el?.text ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// The visible text of the page body, whitespace-collapsed.
  String get plainText {
    final root = document?.body ?? document?.documentElement;
    if (root == null) return '';
    return root.text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}

/// Fetches a page's HTML. Implementations pick the right backend per platform.
abstract class PageFetcher {
  /// Loads [url] and returns its HTML. Throws [PageFetchException] on failure.
  Future<FetchedPage> fetch(String url);
}

/// Thrown when a page cannot be fetched. [kind] lets the UI show a friendly,
/// backend-independent message.
class PageFetchException implements Exception {
  PageFetchException(this.message, {this.kind = PageFetchErrorKind.unknown});

  final String message;
  final PageFetchErrorKind kind;

  @override
  String toString() => 'PageFetchException($kind): $message';
}

enum PageFetchErrorKind { network, timeout, unsupportedPlatform, http, unknown }

