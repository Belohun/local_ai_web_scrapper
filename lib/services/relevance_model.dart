import 'dart:math' as math;

/// A small, fully on-device relevance model tuned for **finding sales leads /
/// offers for a metal (steel) trading business** — think the product range of
/// stanhandel.pl: blachy, rury, pręty, profile, kątowniki, płaskowniki,
/// ceowniki, dwuteowniki, siatki, stal nierdzewna / ocynkowana, aluminium,
/// miedź, mosiądz, plus services like cięcie and gięcie.
///
/// It matches by **meaning, not by exact phrase**, and is bilingual
/// (Polish + English):
///
/// * Polish diacritics are folded (ł→l, ą→a, ś→s …) so "miedź" and "miedzi"
///   match, and users can type without diacritics.
/// * words are reduced to stems and matched on a prefix basis, so Polish
///   inflection works ("blacha" / "blachy" / "blach", "rura" / "rury" / "rur").
/// * the query is expanded with domain synonyms across both languages
///   ("blacha" ↔ "sheet/plate", "rura" ↔ "pipe/tube", "cennik" ↔ "offer/price").
/// * snippets that look like an actual metal **offer/lead** (mention products,
///   pricing, wholesale, supplier…) get a small affinity boost.
///
/// This is an on-device stand-in for **Gemma 3 Nano E2B** (`gemma-3n-E2B-it`)
/// — the best-fit model from flutter_gemma's capability matrix for this use
/// case: it is strongly multilingual (140+ languages, incl. Polish), supports
/// function calling (great for emitting structured leads) and multimodal input,
/// yet stays phone-friendly at ~2B effective parameters (MatFormer + per-layer
/// embeddings). The rule-based engine here approximates its relevance behaviour
/// without the model download / inference cost.
class RelevanceModel {
  RelevanceModel({
    this.name = 'gemma-3n-E2B-it',
    Map<String, List<String>>? industries,
    List<String>? searchSeeds,
  })  : _industries = industries ?? defaultIndustries,
        _searchSeeds = searchSeeds ?? defaultSearchSeeds,
        _industryStems = {
          for (final triggers in (industries ?? defaultIndustries).values)
            ...triggers,
        };

  /// A label for the model, surfaced in the UI/logs.
  final String name;

  // After diacritic folding everything is plain ASCII letters/digits.
  static final RegExp _tokenPattern = RegExp(r'[a-z0-9]+');

  static const Map<String, String> _diacritics = {
    'ą': 'a', 'ć': 'c', 'ę': 'e', 'ł': 'l', 'ń': 'n',
    'ó': 'o', 'ś': 's', 'ź': 'z', 'ż': 'z',
  };

  // Common words (English + Polish) that add noise rather than signal.
  static const Set<String> _stopWords = {
    // English
    'the', 'a', 'an', 'and', 'or', 'but', 'of', 'to', 'in', 'on', 'for',
    'with', 'at', 'by', 'from', 'is', 'are', 'was', 'were', 'be', 'been',
    'this', 'that', 'these', 'those', 'it', 'its', 'as', 'we', 'you',
    'they', 'he', 'she', 'them', 'their', 'my', 'your', 'our', 'how',
    'what', 'where', 'find', 'show', 'me', 'all', 'any', 'do', 'does',
    // Polish (diacritics already folded)
    'na', 'ze', 'dla', 'oraz', 'lub', 'albo', 'jest', 'sa',
    'sie', 'od', 'po', 'za', 'przy', 'jako', 'tez', 'aby', 'czy',
    'nie', 'tak', 'jak', 'nasz', 'nasza', 'nasze', 'ich', 'oni', 'byc',
    'pod', 'nad', 'bez', 'tym', 'ten', 'tej',
  };

  /// Related-term groups (concepts). Keys are short Polish/English roots so that
  /// inflected forms relate via prefix matching. Each query term that relates to
  /// a key is expanded with that group's terms.
  static const Map<String, List<String>> _synonyms = {
    // ---- Metal products (Polish <-> English) ----
    'stal': ['steel', 'metal', 'hutnicz', 'stalow', 'wyrob', 'czarna'],
    'blach': ['sheet', 'plate', 'arkusz', 'tafla', 'blacha', 'ryflowan',
      'goracowalcowan', 'walcowan', 'ocynkowan', 'atest'],
    'rur': ['pipe', 'tube', 'rurow', 'rura', 'bezszwow', 'szew', 'spawan'],
    'pret': ['bar', 'rod', 'drut', 'wire', 'zbrojen', 'preta'],
    'katown': ['angle', 'katownik', 'rownoramienn'],
    'plaskown': ['flat', 'flatbar', 'plaskownik', 'taśma', 'tasma'],
    'ceown': ['channel', 'upn', 'ceownik', 'unp'],
    'dwuteow': ['beam', 'ipe', 'ipn', 'heb', 'hea', 'dwuteownik', 'teownik'],
    'profil': ['profile', 'section', 'ksztaltow', 'zamkniet', 'profilowan'],
    'siatk': ['mesh', 'netting', 'siatka', 'ogrodzeni'],
    'zbrojen': ['rebar', 'reinforc', 'zbrojeniow', 'pret', 'fi'],
    'nierdzew': ['stainless', 'inox', 'nierdzewn', 'kwasoodporn', 'ss'],
    'ocynk': ['galvaniz', 'zinc', 'cynk', 'ocynkowan', 'ocynkowana'],
    'alumin': ['aluminium', 'aluminum', 'alu'],
    'miedz': ['copper', 'miedzian'],
    'mosiadz': ['brass', 'mosiezn'],
    'krag': ['coil', 'krazek', 'tasma', 'tasmy'],
    // ---- Services ----
    'ciec': ['cutting', 'cut', 'ciecie', 'cieta', 'palenie', 'gilotyn'],
    'giec': ['bending', 'bend', 'giecie', 'krawedziow'],
    'transport': ['delivery', 'dostawa', 'dostawy', 'wysylka', 'spedycja'],
    // ---- Sales / lead signals ----
    'ofert': ['offer', 'oferta', 'cennik', 'price', 'wycena', 'quote',
      'zapytanie', 'inquiry', 'rfq', 'asortyment', 'katalog'],
    'cennik': ['price', 'pricelist', 'oferta', 'wycena', 'cena', 'cost',
      'pricing'],
    'hurt': ['wholesale', 'hurtownia', 'hurtow', 'bulk', 'b2b'],
    'dostawca': ['supplier', 'producent', 'manufacturer', 'dystrybutor',
      'distributor', 'vendor', 'wholesaler'],
    'sprzedaz': ['sale', 'sales', 'sell', 'sprzedaz', 'handel', 'sklep',
      'shop', 'store'],
    'magazyn': ['warehouse', 'stock', 'available', 'dostepn', 'zapas'],
    // ---- Generic commerce / contact (still useful for leads) ----
    'price': ['cost', 'fee', 'pricing', 'plan', 'rate', 'charge', 'quote',
      'cena', 'cennik', 'tariff'],
    'cost': ['price', 'fee', 'expense', 'charge', 'pricing', 'cena'],
    'email': ['mail', 'contact', 'address', 'kontakt'],
    'contact': ['email', 'phone', 'reach', 'support', 'enquiry', 'inquiry',
      'kontakt', 'address'],
    'phone': ['call', 'telephone', 'mobile', 'number', 'contact', 'tel',
      'telefon'],
    'ship': ['shipping', 'delivery', 'deliver', 'postage', 'dispatch',
      'dostawa', 'transport'],
    'delivery': ['shipping', 'ship', 'postage', 'dispatch', 'dostawa',
      'transport'],
    'return': ['refund', 'exchange', 'warranty', 'guarantee', 'gwarancj'],
    'about': ['company', 'team', 'firma', 'about', 'onas'],
  };

  /// Stems that signal a genuine metal offer/lead. A snippet containing these
  /// gets a small affinity boost so product/offer text outranks page chrome.
  static const Set<String> _domainTerms = {
    'stal', 'blach', 'rur', 'pret', 'katown', 'plaskown', 'ceown', 'dwuteow',
    'teown', 'profil', 'ksztaltow', 'siatk', 'zbrojen', 'nierdzew', 'ocynk',
    'alumin', 'miedz', 'mosiadz', 'krag', 'ofert', 'cennik', 'cena', 'hurt',
    'dostawca', 'producent', 'dystrybutor', 'sprzedaz', 'asortyment', 'magazyn',
    'wycena', 'tona', 'kg', 'mm', 'hutnicz', 'wyrob', 'ryflowan', 'bezszwow',
    'atest',
  };

  /// Stems that name a StanHandel-style metal product (Polish + English roots).
  static const Set<String> _productTerms = {
    // Polish roots
    'stal', 'blach', 'rur', 'pret', 'katown', 'plaskown', 'ceown', 'dwuteow',
    'teown', 'profil', 'ksztaltow', 'siatk', 'zbrojen', 'nierdzew', 'ocynk',
    'alumin', 'miedz', 'mosiadz', 'krag', 'hutnicz', 'wyrob', 'drut',
    'ryflowan', 'goracowalcowan', 'walcowan', 'bezszwow', 'atest',
    // English roots
    'steel', 'sheet', 'plate', 'pipe', 'tube', 'angle', 'channel', 'beam',
    'mesh', 'rebar', 'stainless', 'inox', 'galvan', 'aluminum', 'copper',
    'brass', 'coil', 'section', 'metal',
  };

  /// Stems that signal a commercial offer / sales context.
  static const Set<String> _offerTerms = {
    'ofert', 'cennik', 'cena', 'hurt', 'dostawca', 'producent', 'dystrybutor',
    'sprzedaz', 'asortyment', 'magazyn', 'wycena', 'sklep', 'oferuj', 'zamow',
  };

  /// Stems that signal contact details.
  static const Set<String> _contactTerms = {
    'email', 'mail', 'kontakt', 'tel', 'telefon', 'phone',
  };

  /// Industries that typically **buy** StanHandel's metal products, mapped to a
  /// readable label. Used to flag a scraped company as a potential lead even if
  /// the page itself doesn't quote a product — a fabrication shop or a
  /// construction firm is a prospect for steel.
  static const Map<String, List<String>> defaultIndustries = {
    'Construction / structures': ['budownictw', 'budowlan', 'konstrukcj',
      'hala', 'zbrojen', 'beton', 'wiata', 'schod', 'balustrad', 'deweloper',
      'dachow', 'zadaszen'],
    'Warehouse / hall builders': ['magazynow', 'wiata', 'zadaszen'],
    'Bridge builders': ['most', 'mostow', 'wiadukt', 'estakad', 'kladk'],
    'Fencing / gates': ['ogrodzeni', 'brama', 'plot', 'przesl', 'balustrad'],
    'Metalwork / welding': ['slusarstw', 'slusarsk', 'slusarni', 'spawalnictw',
      'spawaln', 'kowalstw', 'warsztat', 'obrobk', 'cnc', 'laser', 'gilotyn',
      'mechaniczn'],
    'Manufacturing / industrial': ['produkcj', 'produkcyjn', 'fabryk',
      'przemysl', 'zaklad', 'maszyn'],
    'Cranes / lifting equipment': ['suwnic', 'podnosnik', 'dzwig', 'wciagnik',
      'wciagark', 'zurawi'],
    'Mining machinery': ['gornicz', 'gornictw', 'kopalni'],
    'Containers / tanks / silos': ['kontener', 'silos', 'cystern', 'zbiornik'],
    'Automotive / trailers / trucks': ['motoryzacj', 'przyczep', 'naczep',
      'samochod', 'auto', 'ciezarow'],
    'Transport / logistics': ['transportow', 'spedycj', 'logistyk'],
    'Transport packaging': ['opakowan', 'palet'],
    'Shipyards': ['stoczni', 'okretow'],
    'Agriculture': ['rolnictw', 'rolnicz', 'gospodarstw', 'agro'],
    'Furniture / interiors': ['mebl', 'meblarsk', 'wyposazeni', 'wnetrz'],
    'Installations / HVAC': ['instalacj', 'wentylacj', 'hydraulik',
      'ogrzewani', 'klimatyzacj'],
    'Pipelines / water / sewage': ['rurociag', 'gazociag', 'kanalizacj',
      'wodociag', 'przesyl'],
    'Heating / boilers': ['piec', 'kociol', 'kotl', 'kotlarni', 'palenisk'],
    'Energy / renewables': ['energetyk', 'energetyczn', 'fotowoltaik', 'oze',
      'solarn', 'panel'],
    'Advertising / signage': ['reklam', 'reklamow', 'szyld', 'oznakowan'],
    'Cement plants': ['cementown', 'cement'],
    'Steel mills / wholesalers': ['walcowni', 'huta', 'hutnicz', 'hurtowni'],
  };

  /// The active industry rules (defaults or overridden via settings).
  final Map<String, List<String>> _industries;

  /// All industry trigger stems flattened, for affinity scoring.
  final Set<String> _industryStems;

  /// A diversified set of seed search queries used to **probe an on-site search
  /// bar** when the app is prospecting (no explicit user query).
  ///
  /// This mirrors Perplexity's "query fan-out" methodology: rather than firing a
  /// single vague search, the broad goal ("find metal sales leads") is broken
  /// into several concrete, high-signal sub-queries spanning StanHandel's core
  /// product range, so the site's own search surfaces the most relevant
  /// offer/product pages. They are ordered from most to least general.
  static const List<String> defaultSearchSeeds = [
    'blacha',
    'blacha stalowa',
    'blacha gorącowalcowana',
    'blacha ocynkowana',
    'blacha ryflowana',
    'blacha z atestem',
    'wyroby hutnicze',
    'rura',
    'rura bezszwowa',
    'rura ze szwem',
    'profil zamknięty',
    'ceownik',
    'dwuteownik',
    'kątownik',
  ];

  /// The active seed queries (defaults or overridden via settings).
  final List<String> _searchSeeds;

  /// The diversified seed search queries (see [defaultSearchSeeds]).
  List<String> get searchSeeds => _searchSeeds;

  String _fold(String s) {
    final lower = s.toLowerCase();
    final buffer = StringBuffer();
    for (final ch in lower.split('')) {
      buffer.write(_diacritics[ch] ?? ch);
    }
    return buffer.toString();
  }

  List<String> _rawTokens(String text) {
    final folded = _fold(text);
    return _tokenPattern
        .allMatches(folded)
        .map((m) => m.group(0)!)
        .where((t) => t.length > 1 && !_stopWords.contains(t))
        .toList();
  }

  List<String> _stems(String text) => _rawTokens(text).map(_stem).toList();

  /// A light, rule-based stemmer. It folds diacritics first (so it also works
  /// on the raw synonym lists) and trims common English suffixes; Polish
  /// inflection is handled by prefix matching in [_related].
  String _stem(String word) {
    var w = _fold(word);
    if (w.length <= 3) return w;

    void strip(String suffix, int minLen) {
      if (w.length > minLen && w.endsWith(suffix)) {
        w = w.substring(0, w.length - suffix.length);
      }
    }

    if (w.endsWith('ies') && w.length > 4) {
      w = '${w.substring(0, w.length - 3)}y';
    } else {
      strip('ation', 6);
      strip('ments', 6);
      strip('ment', 5);
      strip('ness', 5);
      strip('ing', 5);
      strip('edly', 5);
      strip('ed', 4);
      strip('ly', 4);
      strip('es', 4);
      strip('s', 3);
    }
    return w;
  }

  bool _related(String a, String b) {
    if (a == b) return true;
    if (a.length >= 3 && b.length >= 3) {
      if (a.startsWith(b) || b.startsWith(a)) return true;
    }
    return false;
  }

  /// The concept group for a single query stem: the stem itself at full weight
  /// plus its related terms at a reduced weight.
  Map<String, double> _conceptGroup(String queryStem) {
    final group = <String, double>{queryStem: 1.0};
    for (final entry in _synonyms.entries) {
      if (_related(_stem(entry.key), queryStem)) {
        for (final syn in entry.value) {
          final s = _stem(syn);
          final existing = group[s];
          if (existing == null || 0.6 > existing) group[s] = 0.6;
        }
      }
    }
    return group;
  }

  /// Builds a weighted query concept vector (typed terms + related terms),
  /// used for cosine similarity.
  Map<String, double> _expandQuery(List<String> queryStems) {
    final weights = <String, double>{};
    for (final stem in queryStems.toSet()) {
      for (final entry in _conceptGroup(stem).entries) {
        final existing = weights[entry.key];
        if (existing == null || entry.value > existing) {
          weights[entry.key] = entry.value;
        }
      }
    }
    return weights;
  }

  Map<String, double> _termFrequency(List<String> stems) {
    final counts = <String, double>{};
    for (final stem in stems) {
      counts[stem] = (counts[stem] ?? 0) + 1;
    }
    return counts;
  }

  double _norm(Iterable<double> values) =>
      math.sqrt(values.fold<double>(0, (sum, x) => sum + x * x));

  double _cosine(Map<String, double> a, Map<String, double> b) {
    if (a.isEmpty || b.isEmpty) return 0;
    double dot = 0;
    final smaller = a.length <= b.length ? a : b;
    final larger = identical(smaller, a) ? b : a;
    for (final entry in smaller.entries) {
      final exact = larger[entry.key];
      if (exact != null) {
        dot += entry.value * exact;
      } else {
        for (final other in larger.entries) {
          if (_related(entry.key, other.key)) {
            dot += entry.value * other.value * 0.8;
            break;
          }
        }
      }
    }
    final denom = _norm(a.values) * _norm(b.values);
    return denom == 0 ? 0 : (dot / denom).clamp(0.0, 1.0);
  }

  double _matchQuality(
    String member,
    Map<String, double> candidateTf,
    List<String> candidateKeys,
  ) {
    if (candidateTf.containsKey(member)) return 1.0;
    for (final key in candidateKeys) {
      if (_related(member, key)) return 0.85;
    }
    return 0;
  }

  /// How strongly a snippet reads like a metal offer/lead (0..1).
  double _domainAffinity(List<String> stems) {
    if (stems.isEmpty) return 0;
    var hits = 0;
    for (final stem in stems.toSet()) {
      for (final term in _domainTerms) {
        if (_related(term, stem)) {
          hits++;
          break;
        }
      }
      if (hits >= 3) break;
    }
    return hits / 3;
  }

  int _cappedHits(List<String> stems, Set<String> terms, int cap) {
    var hits = 0;
    final seen = <String>{};
    for (final stem in stems) {
      if (!seen.add(stem)) continue;
      for (final term in terms) {
        if (_related(term, stem)) {
          hits++;
          break;
        }
      }
      if (hits >= cap) break;
    }
    return hits;
  }

  /// How strongly a piece of text reads like a **metal sales lead** (0..1):
  /// it mentions products, an offer/price context, a relevant buyer industry,
  /// and/or contact details. Used to rank pages, links and snippets when the
  /// app is prospecting (no explicit user query).
  double leadAffinity(String text) {
    final stems = _stems(text);
    if (stems.isEmpty) return 0;
    final product = _cappedHits(stems, _productTerms, 3) / 3;
    final offer = _cappedHits(stems, _offerTerms, 2) / 2;
    final industry = _cappedHits(stems, _industryStems, 2) / 2;
    final contact = _cappedHits(stems, _contactTerms, 1).toDouble();
    return (product * 0.45 + offer * 0.30 + industry * 0.20 + contact * 0.05)
        .clamp(0.0, 1.0);
  }

  /// Whether [text] mentions a StanHandel-style metal product.
  bool isProductMention(String text) {
    final stems = _stems(text);
    for (final stem in stems) {
      for (final term in _productTerms) {
        if (_related(term, stem)) return true;
      }
    }
    return false;
  }

  /// Readable labels for any buyer industries detected in [text].
  List<String> detectIndustries(String text) {
    final stems = _stems(text).toSet();
    final found = <String>[];
    for (final entry in _industries.entries) {
      final hit = entry.value.any(
        (trigger) => stems.any((stem) => _related(trigger, stem)),
      );
      if (hit) found.add(entry.key);
    }
    return found;
  }

  /// Scores a single [candidate] snippet against the [query] (0..1), by concept
  /// rather than by exact phrase, with a metal-offer affinity boost.
  double score(String query, String candidate) {
    final queryStems = _stems(query);
    if (queryStems.isEmpty) return 0;
    final candidateStems = _stems(candidate);
    if (candidateStems.isEmpty) return 0;

    final candidateTf = _termFrequency(candidateStems);
    final candidateKeys = candidateTf.keys.toList();
    final concepts = queryStems.toSet();

    // Concept coverage: each query word is "satisfied" by itself OR any of its
    // related terms (so "delivery" satisfies "shipping", "sheet" satisfies
    // "blacha").
    double sum = 0;
    for (final concept in concepts) {
      final group = _conceptGroup(concept);
      double best = 0;
      for (final entry in group.entries) {
        final satisfied =
            entry.value * _matchQuality(entry.key, candidateTf, candidateKeys);
        if (satisfied > best) best = satisfied;
      }
      sum += best;
    }
    final coverage = concepts.isEmpty ? 0.0 : sum / concepts.length;
    final cosine = _cosine(_expandQuery(queryStems), candidateTf);

    final base = coverage * 0.7 + cosine * 0.3;
    // Only reward domain affinity for snippets that already match the query,
    // so an offer page for the requested product outranks unrelated chrome.
    final bonus = base > 0 ? _domainAffinity(candidateStems) * 0.12 : 0.0;

    return (base + bonus).clamp(0.0, 1.0);
  }

  /// Ranks [candidates] against [query], returning `(text, score)` pairs sorted
  /// from most to least relevant. Items below [threshold] are dropped, and at
  /// most [topK] items are returned.
  List<MapEntry<String, double>> rank(
    String query,
    Iterable<String> candidates, {
    double threshold = 0.05,
    int topK = 25,
  }) {
    final seen = <String>{};
    final scored = <MapEntry<String, double>>[];

    for (final candidate in candidates) {
      final normalized = candidate.trim();
      if (normalized.isEmpty || !seen.add(normalized)) continue;
      final s = score(query, normalized);
      if (s >= threshold) {
        scored.add(MapEntry(normalized, s));
      }
    }

    scored.sort((a, b) => b.value.compareTo(a.value));
    return scored.take(topK).toList();
  }
}



