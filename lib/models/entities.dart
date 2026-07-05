import 'package:objectbox/objectbox.dart';

import 'agent_models.dart';

/// Status of a prospecting run for a saved [SiteEntity].
enum SiteStatus {
  /// Never scraped yet — ready to run.
  notRun,

  /// A run completed and produced leads.
  completed,

  /// A run finished but the agent is asking for input (a pivot suggestion),
  /// or produced nothing useful — needs the user's attention.
  needsAction,

  /// The last run failed.
  error,
}

/// A website the user wants to prospect for metal sales leads. Persisted so the
/// list of targets (and their last-run state) survives app restarts.
@Entity()
class SiteEntity {
  SiteEntity({
    this.id = 0,
    required this.url,
    this.label = '',
    this.statusIndex = 0,
    this.lastRunAt,
    this.lastLeadCount = 0,
    this.lastError,
    this.decisionQuestion,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  @Id()
  int id;

  /// The website to prospect (normalised URL).
  String url;

  /// A friendly label shown in the list (falls back to the host).
  String label;

  /// Persisted [SiteStatus] index.
  int statusIndex;

  @Property(type: PropertyType.date)
  DateTime? lastRunAt;

  int lastLeadCount;

  String? lastError;

  /// If the last run ended with an agent decision, the question it asked.
  String? decisionQuestion;

  @Property(type: PropertyType.date)
  DateTime createdAt;

  SiteStatus get status =>
      SiteStatus.values[statusIndex.clamp(0, SiteStatus.values.length - 1)];
  set status(SiteStatus value) => statusIndex = value.index;

  String get displayName {
    if (label.trim().isNotEmpty) return label.trim();
    final uri = Uri.tryParse(url);
    final host = uri?.host ?? url;
    return host.startsWith('www.') ? host.substring(4) : host;
  }
}

/// A persisted sales lead aggregated across all site runs.
@Entity()
class LeadEntity {
  LeadEntity({
    this.id = 0,
    required this.company,
    required this.what,
    required this.sourceUrl,
    this.siteUrl = '',
    this.productsRaw = '',
    this.pricesRaw = '',
    this.quantitiesRaw = '',
    this.emailsRaw = '',
    this.phonesRaw = '',
    this.industriesRaw = '',
    this.score = 0,
    this.excerpt,
    DateTime? foundAt,
  }) : foundAt = foundAt ?? DateTime.now();

  @Id()
  int id;

  String company;
  String what;
  String sourceUrl;

  /// The saved site this lead was found through (its [SiteEntity.url]).
  @Index()
  String siteUrl;

  // List fields are stored newline-joined for storage-engine portability.
  String productsRaw;
  String pricesRaw;
  String quantitiesRaw;
  String emailsRaw;
  String phonesRaw;
  String industriesRaw;

  double score;
  String? excerpt;

  @Property(type: PropertyType.date)
  DateTime foundAt;

  /// A stable fingerprint used to avoid persisting duplicate leads.
  @Unique(onConflict: ConflictStrategy.replace)
  String dedupeKey = '';

  List<String> get products => _split(productsRaw);
  List<String> get prices => _split(pricesRaw);
  List<String> get quantities => _split(quantitiesRaw);
  List<String> get emails => _split(emailsRaw);
  List<String> get phones => _split(phonesRaw);
  List<String> get industries => _split(industriesRaw);

  bool get hasContact => emails.isNotEmpty || phones.isNotEmpty;
  String? get primaryPrice => prices.isNotEmpty ? prices.first : null;
  String? get primaryQuantity =>
      quantities.isNotEmpty ? quantities.first : null;
  String? get primaryContact => emails.isNotEmpty
      ? emails.first
      : (phones.isNotEmpty ? phones.first : null);

  static List<String> _split(String raw) => raw.isEmpty
      ? const []
      : raw.split('\n').where((e) => e.trim().isNotEmpty).toList();

  static String _join(List<String> values) => values.join('\n');

  /// Builds a persistable entity from a domain [Lead].
  factory LeadEntity.fromLead(Lead lead, {required String siteUrl}) {
    return LeadEntity(
      company: lead.company,
      what: lead.what,
      sourceUrl: lead.sourceUrl,
      siteUrl: siteUrl,
      productsRaw: _join(lead.products),
      pricesRaw: _join(lead.prices),
      quantitiesRaw: _join(lead.quantities),
      emailsRaw: _join(lead.emails),
      phonesRaw: _join(lead.phones),
      industriesRaw: _join(lead.industries),
      score: lead.score,
      excerpt: lead.excerpt,
    )..dedupeKey = _keyFor(lead, siteUrl);
  }

  static String _keyFor(Lead lead, String siteUrl) {
    final contact = lead.primaryContact ?? '';
    return '${siteUrl.toLowerCase()}|${lead.company.toLowerCase()}'
        '|${lead.what.toLowerCase()}|${lead.sourceUrl.toLowerCase()}'
        '|${contact.toLowerCase()}';
  }
}

/// A configurable buyer-industry rule (label + the trigger stems that detect
/// it). Editable in Settings and consumed by the relevance model.
@Entity()
class IndustrySetting {
  IndustrySetting({
    this.id = 0,
    required this.label,
    this.triggersRaw = '',
    this.enabled = true,
  });

  @Id()
  int id;

  String label;

  /// Comma/newline separated trigger stems.
  String triggersRaw;

  bool enabled;

  List<String> get triggers => triggersRaw
      .split(RegExp(r'[,\n]'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  set triggers(List<String> value) => triggersRaw = value.join(', ');
}

/// A configurable seed query used to probe a site's search bar when prospecting.
@Entity()
class SearchSeedSetting {
  SearchSeedSetting({
    this.id = 0,
    required this.value,
    this.sortOrder = 0,
    this.enabled = true,
  });

  @Id()
  int id;

  String value;

  int sortOrder;

  bool enabled;
}

/// Lifecycle of a generated outreach [EmailDraftEntity].
enum EmailStatus {
  /// Generated by the AI, not yet reviewed/approved.
  draft,

  /// Reviewed and marked ready to send.
  approved,

  /// Handed off to the mail app / sent.
  sent,

  /// The prospect replied.
  replied,

  /// The message bounced.
  bounced,
}

/// A type of tracked outreach activity, recorded as an [OutreachEventEntity].
enum OutreachEventType { drafted, edited, sent, opened, replied, bounced }

/// The sender's own company profile plus AI/outreach preferences. A single row
/// (id fixed to 1) personalises every generated email.
@Entity()
class SenderProfileEntity {
  SenderProfileEntity({
    this.id = 0,
    this.companyName = 'Stan Handel',
    this.senderName = 'Artur Antosiak',
    this.productBlurb = '',
    this.signature = 'Artur Antosiak\n'
        'Przedstawiciel Handlowy\n'
        'Stan Handel Tatiana Wójcik\n'
        'Tel.: +48 608 768 507\n'
        'E: biuro@stanhandel.pl',
    this.replyToEmail = 'biuro@stanhandel.pl',
    this.websiteUrl = 'https://stanhandel.pl',
    this.toneIndex = 1, // EmailTone.friendly
    this.languageIndex = 0, // EmailLanguage.auto
    this.useCloudAi = false,
  });

  @Id()
  int id;

  String companyName;
  String senderName;
  String productBlurb;
  String signature;
  String replyToEmail;
  String websiteUrl;

  /// Persisted `EmailTone` index.
  int toneIndex;

  /// Persisted `EmailLanguage` index.
  int languageIndex;

  /// When true (and Firebase is available), drafts are generated via the cloud
  /// provider; otherwise the on-device template engine is used.
  bool useCloudAi;
}

/// An AI-generated outreach email tied to a lead, with review/send state.
@Entity()
class EmailDraftEntity {
  EmailDraftEntity({
    this.id = 0,
    this.leadDedupeKey = '',
    this.company = '',
    this.toEmail = '',
    this.subject = '',
    this.body = '',
    this.statusIndex = 0,
    this.generatedBy = '',
    DateTime? createdAt,
    this.sentAt,
  }) : createdAt = createdAt ?? DateTime.now();

  @Id()
  int id;

  /// Links back to the originating lead ([LeadEntity.dedupeKey]).
  @Index()
  String leadDedupeKey;

  String company;
  String toEmail;
  String subject;
  String body;

  int statusIndex;

  /// Which provider produced this draft (e.g. `gemini-2.0-flash`).
  String generatedBy;

  @Property(type: PropertyType.date)
  DateTime createdAt;

  @Property(type: PropertyType.date)
  DateTime? sentAt;

  EmailStatus get status =>
      EmailStatus.values[statusIndex.clamp(0, EmailStatus.values.length - 1)];
  set status(EmailStatus value) => statusIndex = value.index;
}

/// A tracked outreach activity (drafted / sent / replied …) for analytics.
@Entity()
class OutreachEventEntity {
  OutreachEventEntity({
    this.id = 0,
    this.draftId = 0,
    this.typeIndex = 0,
    this.note = '',
    DateTime? at,
  }) : at = at ?? DateTime.now();

  @Id()
  int id;

  @Index()
  int draftId;

  int typeIndex;

  String note;

  @Property(type: PropertyType.date)
  DateTime at;

  OutreachEventType get type => OutreachEventType
      .values[typeIndex.clamp(0, OutreachEventType.values.length - 1)];
  set type(OutreachEventType value) => typeIndex = value.index;
}


