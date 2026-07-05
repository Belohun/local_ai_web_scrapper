import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../generated/locale_keys.g.dart';
import '../models/entities.dart';
import '../services/ai/ai_provider_factory.dart';
import '../services/ai/llm_provider.dart';
import '../services/object_box.dart';
import '../services/relevance_model.dart';
import '../theme.dart';
import '../widgets/adaptive.dart';
import '../widgets/native_glass.dart';
import '../widgets/responsive.dart';
import '../widgets/shared.dart';

/// Lets the user tune the two pieces of domain knowledge the relevance model
/// uses while prospecting: the **buyer industries** it recognises and the
/// **seed queries** it fires through a site's search bar.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.objectBox});

  final ObjectBox objectBox;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final objectBox = widget.objectBox;
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: glassAppBar(
        title: LocaleKeys.settings_pageTitle.tr(),
        autoBack: false,
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: AdaptiveIconButton(
              symbol: 'arrow.counterclockwise',
              size: 36,
              onPressed: () => _restoreDefaults(context),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(height: navContentInset(context)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: ContentWidthConstraint(
              child: AdaptiveSegmentedControl(
                labels: [
                  LocaleKeys.settings_tabs_industries.tr(),
                  LocaleKeys.settings_tabs_seeds.tr(),
                  LocaleKeys.settings_tabs_sender.tr(),
                ],
                sfSymbols: const [
                  GlassSymbol('building.2', size: 18),
                  GlassSymbol('magnifyingglass', size: 18),
                  GlassSymbol('person.text.rectangle', size: 18),
                ],
                selectedIndex: _tab,
                color: StanHandelTheme.contrast2,
                onValueChanged: (index) => setState(() => _tab = index),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                _IndustriesTab(objectBox: objectBox),
                _SeedsTab(objectBox: objectBox),
                _SenderTab(objectBox: objectBox),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _restoreDefaults(BuildContext context) async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (_) => CupertinoAlertDialog(
        title: Text(LocaleKeys.settings_restoreDefaults_title.tr()),
        content: Text(LocaleKeys.settings_restoreDefaults_message.tr()),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(LocaleKeys.settings_restoreDefaults_cancel.tr()),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(LocaleKeys.settings_restoreDefaults_restore.tr()),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    widget.objectBox.industries.removeAll();
    widget.objectBox.industries.putMany([
      for (final entry in RelevanceModel.defaultIndustries.entries)
        IndustrySetting(label: entry.key)..triggers = entry.value,
    ]);
    widget.objectBox.seeds.removeAll();
    var order = 0;
    widget.objectBox.seeds.putMany([
      for (final value in RelevanceModel.defaultSearchSeeds)
        SearchSeedSetting(value: value, sortOrder: order++),
    ]);
  }
}

/// A floating, pill-shaped "add" action rendered with a native glass button.
class _FloatingAdd extends StatelessWidget {
  const _FloatingAdd({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: context.useSideNavigation ? 24 : 16,
      bottom: context.useSideNavigation ? 24 : 96,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: StanHandelTheme.contrast.withValues(alpha: 0.18),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: AdaptiveTextButton(
          label: label,
          tint: StanHandelTheme.contrast2,
          onPressed: onPressed,
        ),
      ),
    );
  }
}

// ---- Industries -----------------------------------------------------------

class _IndustriesTab extends StatelessWidget {
  const _IndustriesTab({required this.objectBox});

  final ObjectBox objectBox;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ContentWidthConstraint(
          child: StreamBuilder<List<IndustrySetting>>(
            stream: objectBox.watchIndustries(),
            builder: (context, snapshot) {
              final items = snapshot.data ?? const [];
              if (items.isEmpty) {
                return EmptyState(
                  symbol: 'building.2',
                  title: LocaleKeys.settings_industries_empty_title.tr(),
                  message: LocaleKeys.settings_industries_empty_message.tr(),
                );
              }
              return ListView.separated(
                padding: EdgeInsets.fromLTRB(
                    12, 4, 12, context.bottomBarInset + 20),
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return GlassCard(
                    padding: EdgeInsets.all(12),
                  child: CupertinoListTile(
                    leadingToTitle: 24,
                    backgroundColor: const Color(0x00000000),
                    leading: SizedBox(
                      width: 52,
                      child: AdaptiveSwitch(
                        value: item.enabled,
                        color: StanHandelTheme.contrast2,
                        onChanged: (v) {
                          item.enabled = v;
                          objectBox.industries.put(item);
                        },
                      ),
                    ),
                    title: Text(item.label,
                        style: StanHandelTheme.body
                            .copyWith(fontWeight: FontWeight.w600)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final t in item.triggers) InfoChip(label: t),
                        ],
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(width: 4),
                        AdaptiveIconButton(
                          symbol: 'pencil',
                          size: 38,
                          onPressed: () => _edit(context, item),
                        ),
                        const SizedBox(width: 4),
                        AdaptiveIconButton(
                          symbol: 'trash',
                          iconColor: CupertinoColors.destructiveRed,
                          size: 38,
                          onPressed: () => objectBox.industries.remove(item.id),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
        ),
        _FloatingAdd(label: LocaleKeys.settings_industries_addLabel.tr(), onPressed: () => _edit(context)),
      ],
    );
  }

  Future<void> _edit(BuildContext context, [IndustrySetting? existing]) async {
    final labelController =
        TextEditingController(text: existing?.label ?? '');
    final triggersController =
        TextEditingController(text: existing?.triggers.join(', ') ?? '');
    String? error;

    final saved = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => CupertinoAlertDialog(
          title: Text(existing == null
              ? LocaleKeys.settings_industries_addDialog_titleAdd.tr()
              : LocaleKeys.settings_industries_addDialog_titleEdit.tr()),
          content: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CupertinoTextField(
                  controller: labelController,
                  autofocus: true,
                  placeholder: LocaleKeys.settings_industries_addDialog_labelPlaceholder.tr(),
                ),
                const SizedBox(height: 10),
                CupertinoTextField(
                  controller: triggersController,
                  minLines: 2,
                  maxLines: 4,
                  placeholder: LocaleKeys.settings_industries_addDialog_triggersPlaceholder.tr(),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    LocaleKeys.settings_industries_addDialog_triggersHint.tr(),
                    style: const TextStyle(fontSize: 11),
                    textAlign: TextAlign.center,
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      error!,
                      style: const TextStyle(
                        color: CupertinoColors.destructiveRed,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(LocaleKeys.settings_industries_addDialog_cancel.tr()),
            ),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () {
                if (labelController.text.trim().isEmpty) {
                  setDialogState(() => error = LocaleKeys.settings_industries_addDialog_errorLabel.tr());
                  return;
                }
                if (triggersController.text.trim().isEmpty) {
                  setDialogState(() => error = LocaleKeys.settings_industries_addDialog_errorTrigger.tr());
                  return;
                }
                Navigator.of(dialogContext).pop(true);
              },
              child: Text(LocaleKeys.settings_industries_addDialog_save.tr()),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final item = existing ?? IndustrySetting(label: '');
      item.label = labelController.text.trim();
      item.triggersRaw = triggersController.text.trim();
      objectBox.industries.put(item);
    }
    labelController.dispose();
    triggersController.dispose();
  }
}

// ---- Seed queries ---------------------------------------------------------

class _SeedsTab extends StatelessWidget {
  const _SeedsTab({required this.objectBox});

  final ObjectBox objectBox;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ContentWidthConstraint(
          child: StreamBuilder<List<SearchSeedSetting>>(
            stream: objectBox.watchSeeds(),
            builder: (context, snapshot) {
              final items = snapshot.data ?? const [];
              if (items.isEmpty) {
                return EmptyState(
                  symbol: 'magnifyingglass',
                  title: LocaleKeys.settings_seeds_empty_title.tr(),
                  message: LocaleKeys.settings_seeds_empty_message.tr(),
                );
              }
              return ListView.separated(
                padding: EdgeInsets.fromLTRB(
                    12, 4, 12, context.bottomBarInset + 20),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final item = items[index];
                  return GlassCard(
                    child: CupertinoListTile(
                      leadingToTitle: 24,
                      backgroundColor: const Color(0x00000000),
                      leading: SizedBox(
                        width: 52,
                        child: AdaptiveSwitch(
                          value: item.enabled,
                          color: StanHandelTheme.contrast2,
                          onChanged: (v) {
                            item.enabled = v;
                            objectBox.seeds.put(item);
                          },
                        ),
                      ),
                      title: Text(item.value, style: StanHandelTheme.body),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AdaptiveIconButton(
                            symbol: 'chevron.up',
                            size: 34,
                            enabled: index > 0,
                            onPressed: () => _move(items, index, -1),
                          ),
                          const SizedBox(width: 2),
                          AdaptiveIconButton(
                            symbol: 'chevron.down',
                            size: 34,
                            enabled: index < items.length - 1,
                            onPressed: () => _move(items, index, 1),
                          ),
                          const SizedBox(width: 2),
                          AdaptiveIconButton(
                            symbol: 'trash',
                            iconColor: CupertinoColors.destructiveRed,
                            size: 34,
                            onPressed: () => objectBox.seeds.remove(item.id),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        _FloatingAdd(label: LocaleKeys.settings_seeds_addLabel.tr(), onPressed: () => _add(context)),
      ],
    );
  }

  void _move(List<SearchSeedSetting> items, int index, int delta) {
    final newIndex = index + delta;
    if (newIndex < 0 || newIndex >= items.length) return;
    final reordered = [...items];
    final moved = reordered.removeAt(index);
    reordered.insert(newIndex, moved);
    for (var i = 0; i < reordered.length; i++) {
      reordered[i].sortOrder = i;
    }
    objectBox.seeds.putMany(reordered);
  }

  Future<void> _add(BuildContext context) async {
    final controller = TextEditingController();
    final saved = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: Text(LocaleKeys.settings_seeds_addDialog_title.tr()),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            controller: controller,
            autofocus: true,
            placeholder: LocaleKeys.settings_seeds_addDialog_placeholder.tr(),
            onSubmitted: (_) => Navigator.of(dialogContext).pop(true),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(LocaleKeys.settings_seeds_addDialog_cancel.tr()),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(LocaleKeys.settings_seeds_addDialog_add.tr()),
          ),
        ],
      ),
    );
    if (saved == true && controller.text.trim().isNotEmpty) {
      final count = objectBox.seeds.count();
      objectBox.seeds.put(
        SearchSeedSetting(value: controller.text.trim(), sortOrder: count),
      );
    }
    controller.dispose();
  }
}

// ---- Sender profile & AI --------------------------------------------------

/// Edits the sender's own company profile (used to personalise every generated
/// email) plus the AI drafting preferences: tone, language and whether to use
/// the cloud provider (Firebase AI / Gemini) or the on-device template engine.
class _SenderTab extends StatefulWidget {
  const _SenderTab({required this.objectBox});

  final ObjectBox objectBox;

  @override
  State<_SenderTab> createState() => _SenderTabState();
}

class _SenderTabState extends State<_SenderTab> {
  late final SenderProfileEntity _profile;
  late final TextEditingController _company;
  late final TextEditingController _sender;
  late final TextEditingController _blurb;
  late final TextEditingController _signature;
  late final TextEditingController _replyTo;
  late final TextEditingController _website;
  late int _tone;
  late int _language;
  late bool _useCloud;

  @override
  void initState() {
    super.initState();
    _profile = widget.objectBox.senderProfile();
    _company = TextEditingController(text: _profile.companyName);
    _sender = TextEditingController(text: _profile.senderName);
    _blurb = TextEditingController(text: _profile.productBlurb);
    _signature = TextEditingController(text: _profile.signature);
    _replyTo = TextEditingController(text: _profile.replyToEmail);
    _website = TextEditingController(text: _profile.websiteUrl);
    _tone = _profile.toneIndex.clamp(0, EmailTone.values.length - 1);
    _language =
        _profile.languageIndex.clamp(0, EmailLanguage.values.length - 1);
    _useCloud = _profile.useCloudAi;
  }

  @override
  void dispose() {
    _company.dispose();
    _sender.dispose();
    _blurb.dispose();
    _signature.dispose();
    _replyTo.dispose();
    _website.dispose();
    super.dispose();
  }

  void _save() {
    _profile
      ..companyName = _company.text.trim()
      ..senderName = _sender.text.trim()
      ..productBlurb = _blurb.text.trim()
      ..signature = _signature.text
      ..replyToEmail = _replyTo.text.trim()
      ..websiteUrl = _website.text.trim()
      ..toneIndex = _tone
      ..languageIndex = _language
      ..useCloudAi = _useCloud;
    widget.objectBox.saveSenderProfile(_profile);
    showGlassToast(context, LocaleKeys.settings_sender_savedToast.tr());
  }

  @override
  Widget build(BuildContext context) {
    final cloudAvailable = AiProviderFactory.firebaseAvailable;
    return ContentWidthConstraint(
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, context.bottomBarInset + 20),
        children: [
          IgnorePointer(child: _field(LocaleKeys.settings_sender_companyName.tr(), _company, LocaleKeys.settings_sender_companyPlaceholder.tr())),
          _field(LocaleKeys.settings_sender_yourName.tr(), _sender, LocaleKeys.settings_sender_yourNamePlaceholder.tr()),
          _field(
            LocaleKeys.settings_sender_whatYouOffer.tr(),
            _blurb,
            LocaleKeys.settings_sender_whatYouOfferPlaceholder.tr(),
            maxLines: 3,
          ),
          _field(LocaleKeys.settings_sender_replyToEmail.tr(), _replyTo, LocaleKeys.settings_sender_replyToEmailPlaceholder.tr()),
          _field(LocaleKeys.settings_sender_website.tr(), _website, LocaleKeys.settings_sender_websitePlaceholder.tr()),
          _field(
            LocaleKeys.settings_sender_signature.tr(),
            _signature,
            LocaleKeys.settings_sender_signaturePlaceholder.tr(),
            maxLines: 3,
          ),
          const SizedBox(height: 16),
          Text(LocaleKeys.settings_sender_tone.tr(), style: StanHandelTheme.labelLarge),
          const SizedBox(height: 6),
          AdaptiveSegmentedControl(
            labels: [for (final t in EmailTone.values) t.label],
            selectedIndex: _tone,
            color: StanHandelTheme.contrast2,
            onValueChanged: (i) => setState(() => _tone = i),
          ),
          const SizedBox(height: 16),
          Text(LocaleKeys.settings_sender_language.tr(), style: StanHandelTheme.labelLarge),
          const SizedBox(height: 6),
          AdaptiveSegmentedControl(
            labels: [for (final l in EmailLanguage.values) l.label],
            selectedIndex: _language,
            color: StanHandelTheme.contrast2,
            onValueChanged: (i) => setState(() => _language = i),
          ),
/*          const SizedBox(height: 16),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: CupertinoListTile(
              backgroundColor: const Color(0x00000000),
              title: Text(
                LocaleKeys.settings_sender_cloudAi_title.tr(),
                style: StanHandelTheme.body.copyWith(fontWeight: FontWeight.w600),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  cloudAvailable
                      ? LocaleKeys.settings_sender_cloudAi_subtitleAvailable.tr()
                      : LocaleKeys.settings_sender_cloudAi_subtitleUnavailable.tr(),
                  style: StanHandelTheme.bodySmall,
                ),
              ),
              trailing: AdaptiveSwitch(
                value: _useCloud && cloudAvailable,
                color: StanHandelTheme.contrast2,
                enabled: cloudAvailable,
                onChanged: (v) => setState(() => _useCloud = v),
              ),
            ),
          ),*/
          const SizedBox(height: 20),
          AdaptiveTextButton(
            label: LocaleKeys.settings_sender_saveButton.tr(),
            tint: StanHandelTheme.primary,
            onPressed: _save,
          ),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller,
    String placeholder, {
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: StanHandelTheme.labelLarge),
          const SizedBox(height: 6),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: CupertinoTextField.borderless(
              controller: controller,
              style: StanHandelTheme.body,
              placeholder: placeholder,
              maxLines: maxLines,
              minLines: 1,
            ),
          ),
        ],
      ),
    );
  }
}
