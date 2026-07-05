// Verifies the relevance model matches by context/meaning, not exact phrase.

import 'package:flutter_test/flutter_test.dart';
import 'package:local_ai_web_scrapper/services/relevance_model.dart';

void main() {
  final model = RelevanceModel();

  test('matches related concepts without the exact words', () {
    // "delivery fees" should match a search for "shipping cost" even though
    // neither typed word appears verbatim.
    final related = model.score(
      'shipping cost',
      'Our delivery fees are calculated at checkout based on weight.',
    );
    final unrelated = model.score(
      'shipping cost',
      'Read about our company history and the team behind the brand.',
    );

    expect(related, greaterThan(0.2));
    expect(related, greaterThan(unrelated));
  });

  test('handles inflections via stemming', () {
    // "pricing" should satisfy a query for "price".
    expect(model.score('price', 'See our pricing plans'), greaterThan(0.3));
    expect(model.score('refund', 'Returns and refunds policy'),
        greaterThan(0.3));
  });

  test('ranks the contextually relevant snippet first', () {
    final ranked = model.rank('contact email', [
      'Photos from our latest event.',
      'Reach our support team or send us a message.',
      'Terms and conditions apply to all purchases.',
    ]);

    expect(ranked, isNotEmpty);
    expect(ranked.first.key, contains('support team'));
  });

  test('still rewards exact matches most', () {
    final exact = model.score('warranty', 'Every product ships with a warranty.');
    final related = model.score('warranty', 'We offer refunds and exchanges.');
    expect(exact, greaterThan(related));
  });

  group('metal / steel sales-lead domain', () {
    test('matches Polish products to English equivalents', () {
      // "blacha" (sheet) should match an English "steel sheet/plate" snippet.
      final pl = model.score(
        'blacha',
        'We supply hot-rolled steel sheet and plate in many sizes.',
      );
      expect(pl, greaterThan(0.3));

      // "rura" (pipe) matches "tube/pipe".
      expect(
        model.score('rura', 'Seamless steel tube and pipe stock available.'),
        greaterThan(0.3),
      );
    });

    test('handles Polish inflection and missing diacritics', () {
      // Query without diacritics still matches inflected, accented text.
      final withDiacritics = model.score(
        'stal nierdzewna',
        'Oferujemy stal nierdzewną w arkuszach i rurach.',
      );
      final asciiQuery = model.score(
        'stal nierdzewna',
        'stal nierdzewna, blachy i profile ze stali',
      );
      expect(withDiacritics, greaterThan(0.3));
      expect(asciiQuery, greaterThan(0.3));
    });

    test('prioritises an offer/lead over generic page text', () {
      final ranked = model.rank('blacha ocynkowana', [
        'Polityka prywatności i pliki cookie.',
        'Cennik: blacha ocynkowana w cenie od 5 zł/kg, dostawa cała Polska.',
        'O nas: firma powstała w 1995 roku.',
      ]);
      expect(ranked, isNotEmpty);
      expect(ranked.first.key, contains('Cennik'));
    });

    test('expands lead vocabulary (cennik ↔ offer/price)', () {
      expect(
        model.score('cennik', 'Request a price quote for your order.'),
        greaterThan(0.2),
      );
      expect(
        model.score('dostawca', 'We are a leading steel supplier and producer.'),
        greaterThan(0.2),
      );
    });

    test('leadAffinity is higher for offer/product pages than chrome', () {
      final offer = model.leadAffinity(
        'Oferta: blacha ocynkowana, cennik od 5 zł/kg, hurtownia stali.',
      );
      final chrome = model.leadAffinity(
        'Polityka prywatności i ustawienia plików cookie.',
      );
      expect(offer, greaterThan(chrome));
      expect(offer, greaterThan(0.3));
    });

    test('detects buyer industries relevant to StanHandel', () {
      final industries = model.detectIndustries(
        'Firma zajmuje się ogrodzeniami, bramami i konstrukcjami stalowymi '
        'dla budownictwa.',
      );
      expect(industries, isNotEmpty);
      expect(
        industries.any((i) => i.contains('Construction') || i.contains('Fencing')),
        isTrue,
      );
    });

    test('isProductMention recognises metal products in both languages', () {
      expect(model.isProductMention('Sprzedajemy blachy i rury'), isTrue);
      expect(model.isProductMention('We sell steel sheets and pipes'), isTrue);
      expect(model.isProductMention('A blog about cooking recipes'), isFalse);
    });
  });
}


