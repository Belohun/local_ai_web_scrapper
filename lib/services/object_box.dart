import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/entities.dart';
import '../objectbox.g.dart';
import 'relevance_model.dart';

/// Thin persistence layer over ObjectBox. Owns the [Store] and exposes typed
/// boxes plus a few convenience helpers (seeding defaults, building a relevance
/// model from the user's saved settings).
class ObjectBox {
  ObjectBox._(this.store)
      : sites = store.box<SiteEntity>(),
        leads = store.box<LeadEntity>(),
        industries = store.box<IndustrySetting>(),
        seeds = store.box<SearchSeedSetting>(),
        senderProfiles = store.box<SenderProfileEntity>(),
        drafts = store.box<EmailDraftEntity>(),
        outreachEvents = store.box<OutreachEventEntity>() {
    _seedDefaults();
  }

  final Store store;
  final Box<SiteEntity> sites;
  final Box<LeadEntity> leads;
  final Box<IndustrySetting> industries;
  final Box<SearchSeedSetting> seeds;
  final Box<SenderProfileEntity> senderProfiles;
  final Box<EmailDraftEntity> drafts;
  final Box<OutreachEventEntity> outreachEvents;

  /// Opens (or creates) the on-device database.
  static Future<ObjectBox> open() async {
    final dir = await getApplicationDocumentsDirectory();
    final store = await openStore(
      directory: p.join(dir.path, 'stanhandel-leads'),
      // On sandboxed macOS/iOS apps, ObjectBox creates a POSIX named semaphore
      // for its store lock. The App Sandbox denies `ipc-posix-sem-create`
      // unless the semaphore name is prefixed with an app group ID, which
      // surfaces as StorageException "Operation not permitted" (OBX_ERROR
      // 10199). Passing the app group (also declared in the macOS/iOS
      // entitlements, max 19 chars) lets ObjectBox use an allowed prefix.
      macosApplicationGroup:
          (Platform.isMacOS || Platform.isIOS) ? 'pl.avosoft.scrap' : null,
    );
    return ObjectBox._(store);
  }

  /// Seeds the industry / seed-query settings from the relevance model defaults
  /// the first time the app runs.
  void _seedDefaults() {
    if (sites.isEmpty()) {
      sites.putMany(const [
        // Katalogi firm / giełdy branżowe — dobre źródła leadów dla StanHandel.
        ('https://eurobudowa.pl/firmy', 'Eurobudowa — katalog firm'),
        ('https://panoramafirm.pl', 'Panorama Firm'),
        ('https://metale.pl', 'Metale.pl — giełda metali'),
      ].map((e) => SiteEntity(url: e.$1, label: e.$2)).toList());
    }
    if (industries.isEmpty()) {
      industries.putMany([
        for (final entry in RelevanceModel.defaultIndustries.entries)
          IndustrySetting(label: entry.key)..triggers = entry.value,
      ]);
    }
    if (seeds.isEmpty()) {
      var order = 0;
      seeds.putMany([
        for (final value in RelevanceModel.defaultSearchSeeds)
          SearchSeedSetting(value: value, sortOrder: order++),
      ]);
    }
  }

  // ---- Sites --------------------------------------------------------------

  /// Streams all saved sites, newest first, updating on any change.
  Stream<List<SiteEntity>> watchSites() {
    final query = sites.query()
      ..order(SiteEntity_.createdAt, flags: Order.descending);
    return query
        .watch(triggerImmediately: true)
        .map((q) => q.find());
  }

  // ---- Leads --------------------------------------------------------------

  /// Streams all leads, strongest first.
  Stream<List<LeadEntity>> watchLeads() {
    final query = leads.query()
      ..order(LeadEntity_.score, flags: Order.descending);
    return query.watch(triggerImmediately: true).map((q) => q.find());
  }

  /// Replaces the stored leads for [siteUrl] with [items] (deduped by key).
  void replaceLeadsForSite(String siteUrl, List<LeadEntity> items) {
    final query = leads.query(LeadEntity_.siteUrl.equals(siteUrl)).build();
    final existing = query.find();
    query.close();
    if (existing.isNotEmpty) {
      leads.removeMany(existing.map((e) => e.id).toList());
    }
    if (items.isNotEmpty) leads.putMany(items);
  }

  int get leadCount => leads.count();

  // ---- Settings -----------------------------------------------------------

  /// Streams the industry rules.
  Stream<List<IndustrySetting>> watchIndustries() {
    final query = industries.query()..order(IndustrySetting_.label);
    return query.watch(triggerImmediately: true).map((q) => q.find());
  }

  /// Streams the seed queries in their saved order.
  Stream<List<SearchSeedSetting>> watchSeeds() {
    final query = seeds.query()..order(SearchSeedSetting_.sortOrder);
    return query.watch(triggerImmediately: true).map((q) => q.find());
  }

  /// Builds a [RelevanceModel] reflecting the user's enabled settings.
  RelevanceModel buildModel() {    final industryRules = <String, List<String>>{
      for (final i in industries.getAll())
        if (i.enabled && i.triggers.isNotEmpty) i.label: i.triggers,
    };
    final seedQuery = (seeds.query(SearchSeedSetting_.enabled.equals(true))
          ..order(SearchSeedSetting_.sortOrder))
        .build();
    final seedList = seedQuery
        .find()
        .map((s) => s.value)
        .where((v) => v.trim().isNotEmpty)
        .toList();
    seedQuery.close();

    return RelevanceModel(
      industries: industryRules.isEmpty ? null : industryRules,
      searchSeeds: seedList.isEmpty ? null : seedList,
    );
  }

  void close() => store.close();

  // ---- Outreach: sender profile ------------------------------------------

  /// Returns the single sender profile, creating a default one on first use.
  SenderProfileEntity senderProfile() {
    final existing = senderProfiles.getAll();
    if (existing.isNotEmpty) return existing.first;
    final profile = SenderProfileEntity();
    profile.id = senderProfiles.put(profile);
    return profile;
  }

  /// Streams the sender profile (emits the current one, then on any change).
  Stream<SenderProfileEntity> watchSenderProfile() {
    return senderProfiles
        .query()
        .watch(triggerImmediately: true)
        .map((q) {
      final all = q.find();
      return all.isNotEmpty ? all.first : senderProfile();
    });
  }

  void saveSenderProfile(SenderProfileEntity profile) =>
      senderProfiles.put(profile);

  // ---- Outreach: drafts & events -----------------------------------------

  /// Streams every email draft, newest first.
  Stream<List<EmailDraftEntity>> watchDrafts() {
    final query = drafts.query()
      ..order(EmailDraftEntity_.createdAt, flags: Order.descending);
    return query.watch(triggerImmediately: true).map((q) => q.find());
  }

  /// The existing draft for a given lead (by its dedupe key), if any.
  EmailDraftEntity? draftForLead(String leadDedupeKey) {
    final query =
        drafts.query(EmailDraftEntity_.leadDedupeKey.equals(leadDedupeKey))
            .build();
    final found = query.findFirst();
    query.close();
    return found;
  }

  /// Persists a draft and records a matching outreach event.
  int saveDraft(EmailDraftEntity draft, {OutreachEventType? event}) {
    final id = drafts.put(draft);
    if (event != null) logEvent(id, event);
    return id;
  }

  void logEvent(int draftId, OutreachEventType type, {String note = ''}) {
    outreachEvents.put(
      OutreachEventEntity(draftId: draftId, note: note)..type = type,
    );
  }

  /// Aggregate counts per outreach event type, for the analytics header.
  Map<OutreachEventType, int> outreachStats() {
    final counts = <OutreachEventType, int>{};
    for (final e in outreachEvents.getAll()) {
      counts[e.type] = (counts[e.type] ?? 0) + 1;
    }
    return counts;
  }
}




