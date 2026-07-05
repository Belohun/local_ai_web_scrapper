import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../models/agent_models.dart';
import 'fetching/page_fetcher.dart';
import 'fetching/page_fetcher_factory.dart';
import 'relevance_model.dart';

/// An autonomous **metal sales-lead** prospecting agent.
///
/// Given just a website, it loads the page through a [PageFetcher] (mobile
/// on-device scraper, or plain `http` on desktop), then *navigates the site on
/// its own* (best-first search) towards offer / product / contact / about
/// pages. From each page it assembles a [Lead]: what the prospect offers or
/// would buy, at what price and quantity, who they are and how to reach them,
/// and which StanHandel-relevant industries they fit. Every action is reported
/// through [onStep] so the UI can show the agent "thinking".
class ScraperAgent {
  ScraperAgent({RelevanceModel? model, PageFetcher? fetcher})
      : _model = model ?? RelevanceModel(),
        _fetcher = fetcher ?? createPageFetcher();

  final RelevanceModel _model;
  final PageFetcher _fetcher;

  static const Map<String, String> _plMap = {
    'ą': 'a', 'ć': 'c', 'ę': 'e', 'ł': 'l', 'ń': 'n',
    'ó': 'o', 'ś': 's', 'ź': 'z', 'ż': 'z',
  };

  /// Links whose text/URL contain these (diacritic-folded) words are worth
  /// following when prospecting for a lead.
  static const List<String> _leadNavWords = [
    'oferta', 'ofert', 'cennik', 'cena', 'produkt', 'asortyment', 'katalog',
    'sklep', 'shop', 'store', 'kontakt', 'contact', 'about', 'onas', 'firma',
    'company', 'blach', 'rur', 'profil', 'stal', 'pret', 'hurt', 'dostaw',
    'sprzedaz', 'realizacj', 'wspolprac', 'produkcj',
  ];

  /// Token hints (diacritic-folded) that mark an `<input>` / `<form>` as a
  /// site search box. Used to detect a searchbar we can drive with keywords.
  static const List<String> _searchHints = [
    'search', 'szukaj', 'szukasz', 'wyszukaj', 'wyszukiwarka', 'query',
    'keyword', 'fraza', 'szukana', 'term', 'find',
  ];

  /// Upper bound on how many keyword searches the agent fires through a site's
  /// own search bar in a single run (Perplexity-style query fan-out budget).
  static const int _maxSearchQueries = 6;

  Future<AgentReport> run({
    required String seedUrl,
    int maxPages = 8,
    int maxDepth = 2,
    void Function(AgentStep step)? onStep,
  }) async {
    final start = _normalizeUrl(seedUrl);
    final steps = <AgentStep>[];
    final leads = <Lead>[];

    void emit(AgentStep step) {
      steps.add(step);
      onStep?.call(step);
    }

    final startUri = Uri.tryParse(start);
    if (startUri == null || !startUri.hasScheme) {
      emit(const AgentStep(
          kind: AgentStepKind.error, message: 'Nieprawidłowy adres URL strony.'));
      return AgentReport(
        seedUrl: start,
        leads: const [],
        steps: steps,
        pagesVisited: 0,
        error: 'Nieprawidłowy adres URL strony.',
      );
    }
    final host = _baseHost(startUri.host);

    emit(AgentStep(
      kind: AgentStepKind.start,
      message: 'Przeszukuję $host w poszukiwaniu leadów sprzedażowych metali — '
          'produkty, ceny, kontakty i branże.',
      url: start,
    ));

    final frontier = <_Candidate>[
      _Candidate(url: start, anchor: 'start page', score: 1, depth: 0),
    ];
    final visited = <String>{};
    final queued = <String>{start};
    final discovered = <String, _DiscoveredLink>{};
    String? fatalError;
    var searchProbed = false;

    while (frontier.isNotEmpty && visited.length < maxPages) {
      frontier.sort((a, b) => b.score.compareTo(a.score));
      final current = frontier.removeAt(0);
      if (!visited.add(current.url)) continue;

      emit(AgentStep(
        kind: AgentStepKind.visiting,
        message: 'Odwiedzam ${_short(current.url)}  •  przez "${current.anchor}"',
        url: current.url,
        depth: current.depth,
      ));

      final FetchedPage page;
      try {
        page = await _fetcher.fetch(current.url);
      } catch (e) {
        emit(AgentStep(
          kind: AgentStepKind.skip,
          message: 'Nie udało się załadować strony (${_briefError(e)}). Pomijam.',
          url: current.url,
          depth: current.depth,
        ));
        if (visited.length == 1) {
          fatalError = _friendlyError(e);
          break;
        }
        continue;
      }

      // 1. Assemble lead(s) from this page. A listing page (e.g. a board of
      //    buy/sell offers) yields one lead *per item*; a regular page yields
      //    at most one.
      final pageLeads = _extractLeads(page, current.url, host);
      if (pageLeads.length == 1) {
        final lead = pageLeads.first;
        leads.add(lead);
        emit(AgentStep(
          kind: AgentStepKind.found,
          message: 'Informacja o leadzie (${(lead.score * 100).round()}%): '
              '${_truncate(lead.what, 48)}'
              '${lead.hasContact ? ' • znaleziono kontakt' : ''}',
          url: current.url,
          depth: current.depth,
        ));
      } else if (pageLeads.length > 1) {
        leads.addAll(pageLeads);
        final withContact = pageLeads.where((l) => l.hasContact).length;
        emit(AgentStep(
          kind: AgentStepKind.found,
          message: 'Strona z listą — wyodrębniono ${pageLeads.length} '
              'ofert(y)${withContact > 0 ? ', $withContact z kontaktem' : ''}.',
          url: current.url,
          depth: current.depth,
        ));
      }

      // 2. If this page exposes a search bar, drive it with a fan-out of
      //    keyword queries (Perplexity-style) — but only once per run, and only
      //    while we still have a page budget to spend on the results.
      if (!searchProbed) {
        final probed = _probeSearch(
          page: page,
          pageUrl: current.url,
          host: host,
          depth: current.depth,
          pageBudget: maxPages - visited.length,
          queued: queued,
          visited: visited,
          frontier: frontier,
          discovered: discovered,
          emit: emit,
        );
        if (probed) searchProbed = true;
      }

      // 3. Decide where to navigate next.
      if (current.depth < maxDepth) {
        final links = _extractAnchors(page.rawHtml, current.url, host);
        var newlyQueued = 0;
        for (final link in links) {
          if (visited.contains(link.url) || queued.contains(link.url)) continue;
          final anchor = link.text.isEmpty ? _short(link.url) : link.text;
          final score = _linkScore(anchor, link.url, current.depth + 1);
          if (score <= 0) continue;

          final relevance =
              _model.leadAffinity('${link.text} ${_slugWords(link.url)}');
          final existing = discovered[link.url];
          if (existing == null || score > existing.navScore) {
            discovered[link.url] = _DiscoveredLink(
              url: link.url,
              anchor: anchor,
              navScore: score,
              relevance: relevance,
            );
          }

          frontier.add(_Candidate(
            url: link.url,
            anchor: anchor,
            score: score,
            depth: current.depth + 1,
          ));
          queued.add(link.url);
          newlyQueued++;
        }
        if (newlyQueued > 0) {
          emit(AgentStep(
            kind: AgentStepKind.queued,
            message: 'Dodano $newlyQueued obiecujących linków do kolejki.',
            url: current.url,
            depth: current.depth,
          ));
        }
      }


      // Early stop once we have several solid leads with contact details.
      if (leads.where((l) => l.hasContact && l.products.isNotEmpty).length >= 5) {
        emit(const AgentStep(
          kind: AgentStepKind.info,
          message: 'Zebrano wystarczającą liczbę solidnych leadów — kończę wcześniej.',
        ));
        break;
      }
    }

    final top = _dedupeLeads(leads);
    top.sort((a, b) => b.score.compareTo(a.score));
    final result = top.take(25).toList();

    final decision = fatalError != null
        ? null
        : _buildDecision(
            host: host,
            leads: result,
            discovered: discovered,
            visited: visited,
          );

    emit(AgentStep(
      kind: fatalError != null ? AgentStepKind.error : AgentStepKind.done,
      message: fatalError ??
          'Gotowe. Odwiedzono ${visited.length} stron(ę/y), '
              'zebrano ${result.length} lead(ów).',
    ));

    if (decision != null) {
      emit(const AgentStep(
        kind: AgentStepKind.info,
        message: 'Twoja pomoc byłaby tu przydatna — wygenerowałem opcje poniżej.',
      ));
    }

    return AgentReport(
      seedUrl: start,
      leads: result,
      steps: steps,
      pagesVisited: visited.length,
      error: fatalError,
      decision: decision,
    );
  }

  // ---- Lead extraction ----------------------------------------------------

  /// Extracts lead(s) from a page.
  ///
  /// Crucially, it first removes the **site-wide chrome** (navigation menus,
  /// header, footer, sidebars, cookie bars …) so a lead's text describes the
  /// actual offer rather than the global menu (e.g. the repeated
  /// "W całym serwisie GiełdaBaza firm Oferty pracy…" navigation on metale.pl).
  ///
  /// It then checks whether the page is a **listing** — a board of repeated
  /// offer/company items (like metale.pl/gielda/kupie). If so it returns one
  /// scoped [Lead] *per item*; otherwise it returns a single page-level lead.
  List<Lead> _extractLeads(FetchedPage page, String url, String host) {
    final rawHtml = page.rawHtml;
    final title = _companyName(_clean(page.title), host);

    if (rawHtml.isNotEmpty) {
      final doc = page.document;
      final root = doc?.body ?? doc?.documentElement;
      if (root != null) {
        _stripChrome(root);

        // Listing page? Extract a lead per repeated offer item.
        final items = _findItemContainers(root);
        if (items.length >= 3) {
          final leads = <Lead>[];
          final seen = <String>{};
          for (final item in items) {
            final lead = _leadFromElement(item, url, host, title);
            if (lead == null) continue;
            // Skip near-identical items (e.g. repeated promo blocks).
            final key = '${lead.what}|${lead.excerpt ?? ''}|${lead.sourceUrl}'
                .toLowerCase();
            if (!seen.add(key)) continue;
            leads.add(lead);
            if (leads.length >= 40) break;
          }
          if (leads.isNotEmpty) return leads;
        }

        // Not a listing: a single page-level lead from the cleaned body.
        final single = _leadFromElement(root, url, host, title);
        return single == null ? const [] : [single];
      }
    }

    // Fallback (no/!parseable HTML): a plain-text whole-page extraction.
    final legacy = _extractLeadFromText(page, url, host);
    return legacy == null ? const [] : [legacy];
  }

  /// Removes navigation / header / footer / sidebar / cookie chrome from [root]
  /// in place, so extracted text reflects content, not the global menu.
  void _stripChrome(dom.Element root) {
    const stripTags = [
      'nav', 'header', 'footer', 'aside', 'script', 'style', 'noscript',
      'svg', 'iframe', 'form', 'button', 'select', 'template',
    ];
    for (final tag in stripTags) {
      for (final el in root.querySelectorAll(tag)) {
        el.remove();
      }
    }

    const badWords = [
      'menu', 'nav', 'navbar', 'navigation', 'header', 'footer', 'breadcrumb',
      'cookie', 'sidebar', 'social', 'banner', 'baner', 'newsletter', 'popup',
      'modal', 'login', 'logowanie', 'koszyk', 'cart', 'search', 'szukaj',
      'topbar', 'stopka', 'megamenu', 'submenu', 'widget',
    ];
    for (final el in root.querySelectorAll('[class],[id],[role]')) {
      final hay = _fold(
        '${el.id} ${el.className} ${el.attributes['role'] ?? ''}',
      );
      for (final word in badWords) {
        if (hay.contains(word)) {
          el.remove();
          break;
        }
      }
    }
  }

  /// Finds the dominant group of repeated sibling elements that look like a
  /// list of offers/companies. Returns an empty list when the page is not a
  /// listing.
  List<dom.Element> _findItemContainers(dom.Element root) {
    List<dom.Element> best = const [];
    double bestScore = 0;

    for (final parent in root.querySelectorAll('*')) {
      final children = parent.children;
      if (children.length < 3) continue;

      // Group direct children by a structural signature (tag + first classes).
      final groups = <String, List<dom.Element>>{};
      for (final child in children) {
        final classes = child.className
            .trim()
            .split(RegExp(r'\s+'))
            .where((c) => c.isNotEmpty)
            .take(2)
            .join('.');
        groups.putIfAbsent('${child.localName}|$classes', () => [])
            .add(child);
      }

      for (final group in groups.values) {
        if (group.length < 3) continue;

        var withText = 0;
        var withSignal = 0;
        for (final member in group) {
          final txt = _clean(member.text);
          if (txt.length >= 25) withText++;
          final hasLink = member.querySelector('a[href]') != null;
          if (hasLink || _model.leadAffinity(txt) > 0) withSignal++;
        }
        if (withText < 3) continue;
        if (withSignal < (group.length * 0.6).ceil()) continue;

        final score = group.length + withSignal * 0.5;
        if (score > bestScore) {
          bestScore = score;
          best = group;
        }
      }
    }
    return best;
  }

  /// Builds a [Lead] scoped to a single DOM element (a listing item, or the
  /// whole cleaned page). All product/price/contact/industry extraction is
  /// limited to [el], so chrome from elsewhere on the page can't leak in.
  Lead? _leadFromElement(
    dom.Element el,
    String pageUrl,
    String host,
    String fallbackCompany,
  ) {
    final plain = _clean(el.text);
    if (plain.length < 8) return null;

    final headings = <String>[
      for (final tag in const ['h1', 'h2', 'h3', 'h4'])
        ...el.querySelectorAll(tag).map((e) => _clean(e.text)),
    ].where((s) => s.length > 2).toList();

    final linkTexts =
        el.querySelectorAll('a[href]').map((e) => _clean(e.text)).toList();

    final snippets = <String>[
      ...headings,
      ...el.querySelectorAll('li').map((e) => _clean(e.text)),
      ...el.querySelectorAll('p').map((e) => _clean(e.text)),
      ...el.querySelectorAll('td').map((e) => _clean(e.text)),
      ...linkTexts,
    ].where((s) => s.length > 2).toList();
    if (snippets.isEmpty) snippets.add(plain);

    final productSnippets = snippets.where(_model.isProductMention).toList();
    final rankedProducts = productSnippets
        .map((s) => MapEntry(s, _model.leadAffinity(s)))
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final products = <String>{
      for (final e in rankedProducts) _truncate(e.key, 90),
    }.take(6).toList();

    // Contacts: prefer explicit mailto:/tel: links inside this item, then any
    // address/number in its text.
    final emails = <String>{};
    final phones = <String>{};
    String? detailUrl;
    for (final a in el.querySelectorAll('a[href]')) {
      final href = a.attributes['href']?.trim() ?? '';
      if (href.startsWith('mailto:')) {
        final addr = _clean(href.substring(7).split('?').first);
        if (addr.contains('@')) emails.add(addr);
      } else if (href.startsWith('tel:')) {
        final num = _clean(href.substring(4));
        if (num.replaceAll(RegExp(r'\D'), '').length >= 7) phones.add(num);
      } else {
        detailUrl ??= _resolveOnHost(href, pageUrl, host);
      }
    }
    emails.addAll(_emailsIn(plain));
    phones.addAll(_phonesIn(plain));

    final prices = _extractPricesFromText(plain).take(8).toList();
    final quantities = _extractQuantities(plain).take(8).toList();
    final industries = _model.detectIndustries(plain).take(4).toList();

    // Nothing useful here.
    if (products.isEmpty &&
        prices.isEmpty &&
        emails.isEmpty &&
        phones.isEmpty &&
        industries.isEmpty) {
      return null;
    }

    // A per-item company name: the item's own heading/link beats the page title.
    final itemName = headings.isNotEmpty
        ? headings.first
        : (linkTexts.firstWhere((t) => t.length > 2, orElse: () => ''));
    final company = itemName.isNotEmpty
        ? _truncate(itemName, 70)
        : fallbackCompany;

    var score = _model.leadAffinity('${snippets.take(40).join(' ')} $company');
    if (emails.isNotEmpty || phones.isNotEmpty) score += 0.15;
    if (prices.isNotEmpty) score += 0.10;
    if (products.isNotEmpty) score += 0.10;
    if (industries.isNotEmpty) score += 0.05;
    score = score.clamp(0.0, 1.0);

    final what = products.isNotEmpty
        ? products.first
        : (industries.isNotEmpty
            ? 'Potencjalny nabywca (${industries.first})'
            : 'Ogłoszenie związane z metalami');

    final excerptSource = productSnippets.isNotEmpty
        ? productSnippets.first
        : (snippets.isNotEmpty ? snippets.first : plain);
    final excerpt = _truncate(excerptSource, 320);

    return Lead(
      company: company,
      what: what,
      sourceUrl: detailUrl ?? pageUrl,
      products: products,
      prices: prices,
      quantities: quantities,
      emails: emails.take(6).toList(),
      phones: phones.take(6).toList(),
      industries: industries,
      score: score,
      excerpt: excerpt.isEmpty ? null : excerpt,
    );
  }

  String? _resolveOnHost(String href, String pageUrl, String host) {
    if (href.isEmpty ||
        href.startsWith('#') ||
        href.startsWith('mailto:') ||
        href.startsWith('tel:') ||
        href.startsWith('javascript:')) {
      return null;
    }
    try {
      final resolved = Uri.parse(pageUrl).resolveUri(Uri.parse(href));
      if (resolved.scheme != 'http' && resolved.scheme != 'https') return null;
      if (_baseHost(resolved.host) != host) return null;
      return _normalizeUri(resolved);
    } catch (_) {
      return null;
    }
  }

  Iterable<String> _emailsIn(String text) {
    final re = RegExp(r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}');
    return re.allMatches(text).map((m) => _clean(m.group(0)!)).take(6);
  }

  Iterable<String> _phonesIn(String text) {
    final re = RegExp(
      r'(?:\+?\d{1,3}[ \-]?)?(?:\d[ \-]?){8,11}\d',
    );
    final out = <String>{};
    for (final m in re.allMatches(text)) {
      final raw = m.group(0)!.trim();
      if (raw.replaceAll(RegExp(r'\D'), '').length >= 9) out.add(_clean(raw));
      if (out.length >= 6) break;
    }
    return out;
  }

  List<String> _extractPricesFromText(String plain) {
    final out = <String>{};
    final re = RegExp(
      r'(\d[\d \u00A0]{0,9}(?:[.,]\d{1,2})?)\s?(zł|zl|pln|eur|€|\$|usd)'
      r'(\s?/\s?(?:kg|t|tona|szt|mb|m2|m²|m|rbm))?',
      caseSensitive: false,
    );
    for (final m in re.allMatches(plain)) {
      out.add(_clean(m.group(0)!));
      if (out.length > 24) break;
    }
    return out.toList();
  }

  /// A plain-text fallback used only when the HTML could not be parsed into a
  /// DOM. Works entirely from [FetchedPage.plainText].
  Lead? _extractLeadFromText(FetchedPage page, String url, String host) {
    final plain = _clean(page.plainText);
    if (plain.length < 8) return null;

    final snippets = plain
        .split(RegExp(r'(?<=[.!?])\s+|\n+'))
        .map(_clean)
        .where((s) => s.length > 2)
        .toList();

    final productSnippets = snippets.where(_model.isProductMention).toList();
    final rankedProducts = productSnippets
        .map((s) => MapEntry(s, _model.leadAffinity(s)))
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final products = <String>{
      for (final e in rankedProducts) _truncate(e.key, 90),
    }.take(6).toList();

    final emails = _emailsIn(plain).toSet().take(6).toList();
    final phones = _phonesIn(plain).toSet().take(6).toList();
    final prices = _extractPricesFromText(plain).take(8).toList();
    final quantities = _extractQuantities(plain).take(8).toList();
    final industries = _model.detectIndustries(plain).take(4).toList();

    // Nothing useful on this page.
    if (products.isEmpty &&
        prices.isEmpty &&
        emails.isEmpty &&
        phones.isEmpty &&
        industries.isEmpty) {
      return null;
    }

    final company = _companyName(_clean(page.title), host);

    var score = _model.leadAffinity('${snippets.take(40).join(' ')} $company');
    if (emails.isNotEmpty || phones.isNotEmpty) score += 0.15;
    if (prices.isNotEmpty) score += 0.10;
    if (products.isNotEmpty) score += 0.10;
    if (industries.isNotEmpty) score += 0.05;
    score = score.clamp(0.0, 1.0);

    final what = products.isNotEmpty
        ? products.first
        : (industries.isNotEmpty
            ? 'Potencjalny nabywca (${industries.first})'
            : 'Strona związana z metalami');

    final excerptSource = productSnippets.isNotEmpty
        ? productSnippets.first
        : (snippets.isNotEmpty ? snippets.first : plain);
    final excerpt = _truncate(excerptSource, 320);

    return Lead(
      company: company,
      what: what,
      sourceUrl: url,
      products: products,
      prices: prices,
      quantities: quantities,
      emails: emails,
      phones: phones,
      industries: industries,
      score: score,
      excerpt: excerpt.isEmpty ? null : excerpt,
    );
  }


  List<String> _extractQuantities(String plain) {
    final out = <String>{};
    final re = RegExp(
      r'\d[\d \u00A0]{0,9}(?:[.,]\d{1,3})?\s?'
      r'(?:szt\.?|sztuk[i]?|kg|kilogram[a-z]*|ton[ay]?|tona|mb|m2|m²|cm|mm|'
      r'opak\.?|palet[a-z]*|arkusz[a-z]*|rolk[a-z]*)\b',
      caseSensitive: false,
    );
    for (final m in re.allMatches(plain)) {
      out.add(_clean(m.group(0)!));
      if (out.length > 24) break;
    }
    return out.toList();
  }

  String _companyName(String title, String host) {
    if (title.isEmpty) return host;
    return _truncate(title, 70);
  }

  // ---- Deciding when to ask the user --------------------------------------

  AgentDecision? _buildDecision({
    required String host,
    required List<Lead> leads,
    required Map<String, _DiscoveredLink> discovered,
    required Set<String> visited,
  }) {
    final pivots = discovered.values
        .where((d) => !visited.contains(d.url))
        .toList()
      ..sort((a, b) => b.navScore.compareTo(a.navScore));

    // Nothing useful found yet: offer a pivot to promising unopened sections.
    if (leads.isEmpty && pivots.isNotEmpty) {
      return AgentDecision(
        question: 'Brak wyraźnych informacji o leadach na $host.',
        subtitle: 'Czy mam sprawdzić bardziej obiecującą sekcję?',
        options: [
          for (final p in pivots.take(4))
            AgentOption(
              label: 'Sprawdź "${_truncate(p.anchor, 34)}"',
              kind: AgentOptionKind.navigateFrom,
              value: p.url,
              detail: _short(p.url),
            ),
          const AgentOption(
            label: 'Poszerz wyszukiwanie (przejrzyj więcej stron)',
            kind: AgentOptionKind.broaden,
          ),
        ],
      );
    }

    // Leads found, but promising offer/contact pages remain unexplored.
    final strong = pivots.where((p) => p.relevance >= 0.3).take(3).toList();
    if (leads.isNotEmpty && strong.isNotEmpty) {
      return AgentDecision(
        question: 'Znaleziono ${leads.length} lead(ów). Szukać dalej?',
        subtitle: 'Te strony z ofertami/kontaktami wyglądają obiecująco, '
            'ale jeszcze ich nie otworzyłem.',
        options: [
          for (final p in strong)
            AgentOption(
              label: 'Sprawdź "${_truncate(p.anchor, 34)}"',
              kind: AgentOptionKind.navigateFrom,
              value: p.url,
              detail: _short(p.url),
            ),
          const AgentOption(
            label: 'Nie, zachowaj te leady',
            kind: AgentOptionKind.broaden,
            value: 'dismiss',
          ),
        ],
      );
    }

    return null;
  }

  // ---- Navigation ---------------------------------------------------------

  List<_Anchor> _extractAnchors(String? rawHtml, String baseUrl, String host) {
    if (rawHtml == null) return const [];
    final base = Uri.parse(baseUrl);
    dom.Document document;
    try {
      document = html_parser.parse(rawHtml);
    } catch (_) {
      return const [];
    }

    final anchors = <_Anchor>[];
    final seen = <String>{};
    for (final el in document.querySelectorAll('a[href]')) {
      final href = el.attributes['href']?.trim();
      if (href == null || href.isEmpty) continue;
      if (href.startsWith('#') ||
          href.startsWith('mailto:') ||
          href.startsWith('tel:') ||
          href.startsWith('javascript:')) {
        continue;
      }

      Uri resolved;
      try {
        resolved = base.resolveUri(Uri.parse(href));
      } catch (_) {
        continue;
      }
      if (resolved.scheme != 'http' && resolved.scheme != 'https') continue;
      if (_baseHost(resolved.host) != host) continue; // stay on-site

      final normalized = _normalizeUri(resolved);
      if (!seen.add(normalized)) continue;

      anchors.add(_Anchor(url: normalized, text: _clean(el.text)));
    }
    return anchors;
  }

  double _linkScore(String anchorText, String url, int depth) {
    final slug = _slugWords(url);
    var score = _model.leadAffinity('$anchorText $slug');

    final haystack = _fold('$anchorText $slug');
    for (final word in _leadNavWords) {
      if (haystack.contains(word)) {
        score += 0.4;
        break;
      }
    }

    score += 0.05;
    score -= depth * 0.04;
    return score;
  }

  // ---- On-site search (Perplexity-style keyword fan-out) ------------------

  /// Detects a search bar on the current page and, if found, fires a
  /// diversified set of keyword queries through it — enqueuing each result page
  /// at high priority. Returns `true` when at least one search was queued.
  ///
  /// Mirrors Perplexity's methodology: instead of one vague query, the broad
  /// goal is decomposed into several concrete sub-queries (prioritising terms
  /// the page itself already shows), submitted via the site's own search, so
  /// the most relevant offer/product pages surface directly.
  bool _probeSearch({
    required FetchedPage page,
    required String pageUrl,
    required String host,
    required int depth,
    required int pageBudget,
    required Set<String> queued,
    required Set<String> visited,
    required List<_Candidate> frontier,
    required Map<String, _DiscoveredLink> discovered,
    required void Function(AgentStep step) emit,
  }) {
    if (pageBudget <= 0) return false;
    final form = _findSearchForm(page.rawHtml, pageUrl, host);
    if (form == null) return false;

    final pageText = _clean(page.plainText);
    final budget = pageBudget.clamp(1, _maxSearchQueries);
    final queries = _planSearchQueries(pageText, budget);
    if (queries.isEmpty) return false;

    emit(AgentStep(
      kind: AgentStepKind.searching,
      message: 'Znaleziono wyszukiwarkę — sprawdzam ją ${queries.length} '
          'zapytaniem(ami): ${queries.map((q) => '"$q"').join(', ')}.',
      url: pageUrl,
      depth: depth,
    ));

    var queuedCount = 0;
    for (var i = 0; i < queries.length; i++) {
      final keyword = queries[i];
      final searchUrl = _buildSearchUrl(form, keyword);
      if (searchUrl == null ||
          visited.contains(searchUrl) ||
          queued.contains(searchUrl)) {
        continue;
      }

      final anchor = 'search: $keyword';
      // High base score (above ordinary nav links) so results are explored
      // first, with a slight decay to keep the most general queries on top.
      final score = 3.0 - i * 0.1;
      frontier.add(_Candidate(
        url: searchUrl,
        anchor: anchor,
        score: score,
        depth: depth + 1,
      ));
      queued.add(searchUrl);
      discovered[searchUrl] = _DiscoveredLink(
        url: searchUrl,
        anchor: anchor,
        navScore: score,
        relevance: _model.leadAffinity(keyword),
      );
      queuedCount++;
    }

    if (queuedCount == 0) return false;

    emit(AgentStep(
      kind: AgentStepKind.queued,
      message: 'Dodano $queuedCount stron(ę/y) wyników wyszukiwania do kolejki.',
      url: pageUrl,
      depth: depth,
    ));
    return true;
  }

  /// Picks the keyword queries to run, prioritising product seeds the page
  /// already mentions (so the search stays anchored to what the site sells),
  /// then filling up with the remaining general seeds.
  List<String> _planSearchQueries(String pageText, int max) {
    final folded = _fold(pageText);
    final onPage = <String>[];
    final rest = <String>[];
    for (final seed in _model.searchSeeds) {
      final head = _fold(seed).split(' ').first;
      if (head.length >= 3 && folded.contains(head)) {
        onPage.add(seed);
      } else {
        rest.add(seed);
      }
    }
    return [...onPage, ...rest].take(max).toList();
  }

  /// Finds the best GET search form on the page (one with a text/search input),
  /// or `null` if the page has no usable search bar. POST-only forms are
  /// skipped because the scraper can only issue GET requests.
  _SearchForm? _findSearchForm(String? rawHtml, String pageUrl, String host) {
    if (rawHtml == null) return null;
    dom.Document doc;
    try {
      doc = html_parser.parse(rawHtml);
    } catch (_) {
      return null;
    }

    _SearchForm? best;
    var bestScore = 0;
    for (final form in doc.querySelectorAll('form')) {
      final method = (form.attributes['method'] ?? 'get').toLowerCase();
      if (method == 'post') continue; // can't submit POST with a GET scraper

      // The query input: an explicit search input, or a text input that looks
      // like a search box by its name/id/placeholder/class.
      dom.Element? queryInput;
      for (final input in form.querySelectorAll('input')) {
        final type = (input.attributes['type'] ?? 'text').toLowerCase();
        if (type == 'hidden' ||
            type == 'submit' ||
            type == 'button' ||
            type == 'checkbox' ||
            type == 'radio') {
          continue;
        }
        final name = input.attributes['name']?.trim();
        if (name == null || name.isEmpty) continue;

        if (type == 'search') {
          queryInput = input;
          break;
        }
        final hay = _fold('$name ${input.attributes['id'] ?? ''} '
            '${input.attributes['placeholder'] ?? ''} '
            '${input.attributes['class'] ?? ''} '
            '${input.attributes['aria-label'] ?? ''}');
        if (name.toLowerCase() == 'q' ||
            name.toLowerCase() == 's' ||
            _searchHints.any(hay.contains)) {
          queryInput = input;
          break;
        }
      }
      if (queryInput == null) continue;

      // Resolve the form action onto this host.
      final action = form.attributes['action']?.trim() ?? '';
      final resolvedAction =
          action.isEmpty ? pageUrl : _resolveOnHost(action, pageUrl, host);
      if (resolvedAction == null) continue;

      // Preserve any hidden inputs so the search request stays well-formed.
      final hidden = <String, String>{};
      for (final input in form.querySelectorAll('input')) {
        if ((input.attributes['type'] ?? '').toLowerCase() != 'hidden') {
          continue;
        }
        final name = input.attributes['name']?.trim();
        final value = input.attributes['value']?.trim();
        if (name != null && name.isNotEmpty && value != null) {
          hidden[name] = value;
        }
      }

      // Prefer forms that clearly look like search (role/class/action hints).
      final formHay = _fold('${form.attributes['role'] ?? ''} '
          '${form.attributes['class'] ?? ''} '
          '${form.attributes['id'] ?? ''} $action');
      var score = 1;
      if (_searchHints.any(formHay.contains)) score += 2;
      if ((queryInput.attributes['type'] ?? '').toLowerCase() == 'search') {
        score += 2;
      }

      if (score > bestScore) {
        bestScore = score;
        best = _SearchForm(
          action: resolvedAction,
          queryParam: queryInput.attributes['name']!.trim(),
          hiddenParams: hidden,
        );
      }
    }
    return best;
  }

  /// Builds a GET search URL for [keyword] from a detected [form], keeping any
  /// existing action query params plus the form's hidden inputs.
  String? _buildSearchUrl(_SearchForm form, String keyword) {
    try {
      final uri = Uri.parse(form.action);
      final params = <String, String>{
        ...uri.queryParameters,
        ...form.hiddenParams,
        form.queryParam: keyword,
      };
      return _normalizeUri(uri.replace(queryParameters: params));
    } catch (_) {
      return null;
    }
  }

  // ---- Helpers ------------------------------------------------------------

  List<Lead> _dedupeLeads(List<Lead> leads) {
    final seen = <String>{};
    final out = <Lead>[];
    for (final lead in leads) {
      final contact = lead.primaryContact ?? '';
      final key = '${lead.company.toLowerCase()}|${lead.what.toLowerCase()}'
          '|${lead.sourceUrl.toLowerCase()}|${contact.toLowerCase()}'
          '|${_truncate(lead.excerpt ?? '', 40).toLowerCase()}';
      if (!seen.add(key)) continue;
      out.add(lead);
    }
    return out;
  }

  String _fold(String s) {
    final lower = s.toLowerCase();
    final buffer = StringBuffer();
    for (final ch in lower.split('')) {
      buffer.write(_plMap[ch] ?? ch);
    }
    return buffer.toString();
  }

  /// Strips any residual HTML tags and decodes common entities, then collapses
  /// whitespace — so the UI never shows raw markup.
  String _clean(String input) {
    var t = input.replaceAll(RegExp(r'<[^>]*>'), ' ');
    t = t
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&hellip;', '…');
    // Numeric entities like &#243; or &#x f3;
    t = t.replaceAllMapped(
      RegExp(r'&#(\d+);'),
      (m) => String.fromCharCode(int.tryParse(m.group(1)!) ?? 32),
    );
    t = t.replaceAllMapped(
      RegExp(r'&#x([0-9a-fA-F]+);'),
      (m) => String.fromCharCode(int.tryParse(m.group(1)!, radix: 16) ?? 32),
    );
    return t.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  String _truncate(String s, int max) {
    final t = s.trim().replaceAll(RegExp(r'\s+'), ' ');
    return t.length <= max ? t : '${t.substring(0, max - 1)}…';
  }

  String _slugWords(String url) {
    try {
      final uri = Uri.parse(url);
      return '${uri.path} ${uri.query}'.replaceAll(RegExp(r'[-_/]+'), ' ');
    } catch (_) {
      return url;
    }
  }

  String _baseHost(String host) =>
      host.toLowerCase().startsWith('www.') ? host.substring(4) : host;

  String _normalizeUrl(String input) {
    var url = input.trim();
    if (url.isEmpty) return url;
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    final uri = Uri.tryParse(url);
    return uri == null ? url : _normalizeUri(uri);
  }

  String _normalizeUri(Uri uri) {
    final cleaned = uri.replace(fragment: '');
    var s = cleaned.toString();
    if (s.endsWith('/')) s = s.substring(0, s.length - 1);
    return s;
  }

  String _short(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return url;
    final path = uri.path.isEmpty ? '/' : uri.path;
    return '${uri.host}$path';
  }

  String _briefError(Object e) {
    if (e is PageFetchException) {
      switch (e.kind) {
        case PageFetchErrorKind.timeout:
          return 'przekroczono czas';
        case PageFetchErrorKind.network:
          return 'błąd sieci';
        case PageFetchErrorKind.http:
          return 'błąd serwera';
        case PageFetchErrorKind.unsupportedPlatform:
          return 'nieobsługiwana platforma';
        case PageFetchErrorKind.unknown:
          return 'błąd';
      }
    }
    final s = e.toString();
    if (s.contains('Timeout')) return 'przekroczono czas';
    if (s.contains('Network') || s.contains('Socket')) return 'błąd sieci';
    return 'błąd';
  }

  String _friendlyError(Object e) {
    if (e is PageFetchException) {
      switch (e.kind) {
        case PageFetchErrorKind.unsupportedPlatform:
          return 'Scrapowanie na urządzeniu działa tylko na Androidzie i iOS. '
              'Na komputerze aplikacja używa zwykłego pobierania HTTP.';
        case PageFetchErrorKind.network:
          return 'Nie udało się połączyć ze stroną. Sprawdź adres URL i '
              'połączenie internetowe.';
        case PageFetchErrorKind.timeout:
          return 'Upłynął limit czasu żądania. Strona może być wolna lub niedostępna.';
        case PageFetchErrorKind.http:
        case PageFetchErrorKind.unknown:
          return e.message;
      }
    }
    final message = e.toString();
    if (message.contains('SocketException') ||
        message.contains('Network') ||
        message.contains('Failed host lookup')) {
      return 'Nie udało się połączyć ze stroną. Sprawdź adres URL i połączenie internetowe.';
    }
    if (message.contains('Timeout')) {
      return 'Upłynął limit czasu żądania. Strona może być wolna lub niedostępna.';
    }
    return 'Scrapowanie nie powiodło się: $message';
  }
}

class _Candidate {
  _Candidate({
    required this.url,
    required this.anchor,
    required this.score,
    required this.depth,
  });

  final String url;
  final String anchor;
  final double score;
  final int depth;
}

class _Anchor {
  _Anchor({required this.url, required this.text});

  final String url;
  final String text;
}

class _DiscoveredLink {
  _DiscoveredLink({
    required this.url,
    required this.anchor,
    required this.navScore,
    required this.relevance,
  });

  final String url;
  final String anchor;
  final double navScore;
  final double relevance;
}

/// A detected on-site GET search form: where to submit, which query parameter
/// carries the keyword, and any hidden inputs to preserve.
class _SearchForm {
  _SearchForm({
    required this.action,
    required this.queryParam,
    required this.hiddenParams,
  });

  final String action;
  final String queryParam;
  final Map<String, String> hiddenParams;
}
