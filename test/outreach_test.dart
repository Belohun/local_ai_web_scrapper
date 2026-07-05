import 'package:flutter_test/flutter_test.dart';
import 'package:local_ai_web_scrapper/services/ai/heuristic_provider.dart';
import 'package:local_ai_web_scrapper/services/ai/llm_provider.dart';
import 'package:local_ai_web_scrapper/services/fetching/page_fetcher.dart';

void main() {
  group('detectLanguage', () {
    test('detects Polish from diacritics', () {
      expect(detectLanguage('Blachy ocynkowane i pręty stalowe'),
          EmailLanguage.polish);
    });

    test('detects Polish from keywords without diacritics', () {
      expect(detectLanguage('Firma oferuje stal oraz produkty hutnicze'),
          EmailLanguage.polish);
    });

    test('falls back to English', () {
      expect(detectLanguage('We supply steel sheets and pipes'),
          EmailLanguage.english);
    });
  });

  group('HeuristicProvider (offline drafting)', () {
    const provider = HeuristicProvider();
    const sender = SenderProfile(
      companyName: 'StanHandel',
      senderName: 'Jan Kowalski',
      productBlurb: 'Dostawca wyrobów hutniczych.',
      replyToEmail: 'sprzedaz@stanhandel.pl',
    );

    test('runs offline and is free', () {
      expect(provider.runsOffline, isTrue);
    });

    test('produces a Polish email for a Polish lead with opt-out', () async {
      final result = await provider.draftEmail(
        EmailDraftRequest(
          sender: sender,
          language: EmailLanguage.polish,
          lead: const LeadContext(
            company: 'MetalBud sp. z o.o.',
            what: 'blacha ocynkowana',
            products: ['blacha ocynkowana 2mm'],
            toEmail: 'biuro@metalbud.pl',
          ),
        ),
      );
      expect(result.subject, contains('blacha'));
      expect(result.body, contains('MetalBud sp. z o.o.'));
      expect(result.body.toLowerCase(), contains('rezygnacja'));
      expect(result.generatedBy, 'on-device-template');
    });

    test('produces an English email with opt-out', () async {
      final result = await provider.draftEmail(
        EmailDraftRequest(
          sender: sender,
          language: EmailLanguage.english,
          lead: const LeadContext(
            company: 'SteelWorks Ltd',
            what: 'stainless steel sheets',
            toEmail: 'sales@steelworks.com',
          ),
        ),
      );
      expect(result.body, contains('SteelWorks Ltd'));
      expect(result.body.toUpperCase(), contains('UNSUBSCRIBE'));
    });
  });

  group('FetchedPage parsing', () {
    test('extracts title and plain text from HTML', () {
      final page = FetchedPage(
        url: 'https://example.pl',
        rawHtml: '<html><head><title>  Stal &amp; Metal  </title></head>'
            '<body><h1>Oferta</h1><p>Blachy   i rury</p></body></html>',
      );
      expect(page.title, 'Stal & Metal');
      expect(page.plainText, contains('Oferta'));
      expect(page.plainText, contains('Blachy i rury'));
      expect(page.document, isNotNull);
    });

    test('handles unparseable/empty HTML gracefully', () {
      final page = FetchedPage(url: 'https://x', rawHtml: '');
      expect(page.title, '');
      expect(page.plainText, '');
    });
  });
}

