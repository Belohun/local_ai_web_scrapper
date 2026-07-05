import 'llm_provider.dart';

/// A fully **on-device**, zero-cost [LlmProvider] that assembles outreach
/// emails from templates. It is the always-available fallback (and the default
/// free tier): no network, no API key, complete privacy.
///
/// The copy is deliberately simple but personalised — it weaves in the
/// prospect's company, the specific product/interest the agent detected, the
/// sender's own offer, and a mandatory opt-out line (compliance is enforced
/// here, not left to the user).
class HeuristicProvider implements LlmProvider {
  const HeuristicProvider();

  @override
  String get name => 'on-device-template';

  @override
  bool get runsOffline => true;

  @override
  Future<EmailDraftResult> draftEmail(EmailDraftRequest request) async {
    final lead = request.lead;
    final sender = request.sender;

    final language = request.language == EmailLanguage.auto
        ? detectLanguage(
            '${lead.company} ${lead.what} ${lead.products.join(' ')} '
            '${lead.excerpt ?? ''}',
          )
        : request.language;

    final polish = language == EmailLanguage.polish;
    final interest = lead.products.isNotEmpty
        ? lead.products.first
        : (lead.industries.isNotEmpty ? lead.industries.first : lead.what);

    final subject = polish
        ? 'Stal „na już" — ${_short(interest, 42)}'
        : 'Partnership — ${_short(interest, 42)}';

    final body = polish
        ? _polishBody(sender, lead, interest, request.tone)
        : _englishBody(sender, lead, interest, request.tone);

    return EmailDraftResult(subject: subject, body: body, generatedBy: name);
  }

  String _polishBody(
    SenderProfile s,
    LeadContext lead,
    String interest,
    EmailTone tone,
  ) {
    final greeting =
        tone == EmailTone.formal ? 'Szanowni Państwo,' : 'Dzień dobry,';

    // Prefer the sender's own product blurb; otherwise fall back to StanHandel's
    // standard offer bullets from the reference email.
    final offer = s.productBlurb.isNotEmpty
        ? s.productBlurb
        : '- Rury bezszwowe (od fi 13,5 aż do fi 711)\n'
            '- Arkusze blachy gorącowalcowanej od 0,5 mm do 120 mm '
            '(możliwość docięcia na wymiar)\n'
            '- Kształtowniki stalowe i profile zamknięte.';

    final orderTerms = s.websiteUrl.isNotEmpty
        ? 'konkurencyjne warunki zamówień: ${s.websiteUrl}'
        : 'konkurencyjne warunki zamówień';

    return '''
$greeting

czy zdarza się, że potrzebują Państwo stali „na już", a dostawca nie ma jej na stanie?

W ${s.companyName} dbamy o to, by nasi klienci nie tracili czasu na poszukiwanie materiału – posiadamy własny magazyn i szeroki asortyment gotowy do natychmiastowej wysyłki lub odbioru jeszcze tego samego dnia. Co najważniejsze, zapewniamy $orderTerms.

Dostarczamy m.in.:

$offer

Jeśli w ${lead.company} chcą Państwo sprawdzić dostępność konkretnego materiału (np. $interest), możemy od razu wysłać aktualną listę w PDF. Zachęcamy, by zadzwonić i omówić ewentualne szczegóły.

Pozdrawiam serdecznie

${_signature(s)}

—
Jeśli nie chcą Państwo otrzymywać takich wiadomości, proszę odpowiedzieć „REZYGNACJA".''';
  }

  String _englishBody(
    SenderProfile s,
    LeadContext lead,
    String interest,
    EmailTone tone,
  ) {
    final greeting = tone == EmailTone.formal ? 'Dear Sir or Madam,' : 'Hello,';
    final blurb = s.productBlurb.isNotEmpty
        ? s.productBlurb
        : 'We supply steel and metal products (sheets, pipes, profiles, bars, '
            'stainless and galvanised steel) with cut-to-size and bending.';
    return '''
$greeting

I'm reaching out to ${lead.company} regarding $interest. $blurb

We'd be glad to prepare a quote tailored to your needs — just let us know which products and quantities you're interested in.

${_signature(s)}

—
If you'd prefer not to receive these messages, reply with "UNSUBSCRIBE".''';
  }

  String _signature(SenderProfile s) {
    if (s.signature.isNotEmpty) return s.signature;
    final lines = <String>[
      if (s.senderName.isNotEmpty) s.senderName,
      s.companyName,
      if (s.replyToEmail.isNotEmpty) s.replyToEmail,
      if (s.websiteUrl.isNotEmpty) s.websiteUrl,
    ];
    return lines.join('\n');
  }

  String _short(String s, int max) {
    final t = s.trim().replaceAll(RegExp(r'\s+'), ' ');
    return t.length <= max ? t : '${t.substring(0, max - 1)}…';
  }
}

