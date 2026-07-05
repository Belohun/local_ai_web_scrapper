import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../generated/locale_keys.g.dart';
import '../models/entities.dart';
import '../services/object_box.dart';
import '../theme.dart';
import '../widgets/adaptive.dart';
import '../widgets/native_glass.dart';
import '../widgets/responsive.dart';
import '../widgets/shared.dart';
import 'site_run_page.dart';

/// The home page: the list of websites to prospect for leads, with the ability
/// to add more and to launch a scraping run per site. Each row shows a status
/// icon (never run / completed / needs action / error).
class SitesPage extends StatelessWidget {
  const SitesPage({super.key, required this.objectBox});

  final ObjectBox objectBox;

  @override
  Widget build(BuildContext context) {
    final topInset = navContentInset(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: glassAppBar(
        title: LocaleKeys.sites_pageTitle.tr(),
        autoBack: false,
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: AdaptiveIconButton(
              symbol: 'plus',
              tint: StanHandelTheme.primary,
              size: 36,
              onPressed: () => _addSite(context),
            ),
          ),
        ],
      ),
      body: StreamBuilder<List<SiteEntity>>(
        stream: objectBox.watchSites(),
        builder: (context, snapshot) {
          final sites = snapshot.data ?? const [];
          if (sites.isEmpty) {
            return Padding(
              padding: EdgeInsets.only(top: topInset),
              child: EmptyState(
                symbol: 'globe',
                title: LocaleKeys.sites_empty_title.tr(),
                message: LocaleKeys.sites_empty_message.tr(),
                action: CupertinoButton.filled(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  onPressed: () => _addSite(context),
                  child: Text(LocaleKeys.sites_empty_action.tr()),
                ),
              ),
            );
          }
          return ContentWidthConstraint(
            child: ListView.separated(
              padding: EdgeInsets.fromLTRB(12, topInset, 12, context.bottomBarInset),
              itemCount: sites.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) =>
                  _SiteTile(site: sites[index], objectBox: objectBox),
            ),
          );
        },
      ),
    );
  }

  Future<void> _addSite(BuildContext context) async {
    final result = await showCupertinoDialog<_SiteFormResult>(
      context: context,
      builder: (_) => const _SiteFormDialog(),
    );
    if (result == null) return;
    objectBox.sites.put(
      SiteEntity(url: _normalizeUrl(result.url), label: result.label),
    );
  }

  static String _normalizeUrl(String input) {
    var url = input.trim();
    if (url.isEmpty) return url;
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    final uri = Uri.tryParse(url);
    if (uri == null) return url;
    var s = uri.replace(fragment: '').toString();
    if (s.endsWith('/')) s = s.substring(0, s.length - 1);
    return s;
  }
}

class _SiteTile extends StatelessWidget {
  const _SiteTile({required this.site, required this.objectBox});

  final SiteEntity site;
  final ObjectBox objectBox;

  ({String symbol, Color color, String label}) _statusVisual() {
    switch (site.status) {
      case SiteStatus.notRun:
        return (
          symbol: 'circle.dashed',
          color: StanHandelTheme.contrast3,
          label: LocaleKeys.sites_status_notRun.tr(),
        );
      case SiteStatus.completed:
        return (
          symbol: 'checkmark.circle.fill',
          color: CupertinoColors.activeGreen,
          label: LocaleKeys.sites_status_completed.tr(namedArgs: {'count': site.lastLeadCount.toString()}),
        );
      case SiteStatus.needsAction:
        return (
          symbol: 'exclamationmark.triangle.fill',
          color: CupertinoColors.activeOrange,
          label: site.decisionQuestion ?? LocaleKeys.sites_status_needsAction.tr(),
        );
      case SiteStatus.error:
        return (
          symbol: 'xmark.circle.fill',
          color: StanHandelTheme.error,
          label: site.lastError ?? LocaleKeys.sites_status_error.tr(),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _statusVisual();
    final canRerun = site.status != SiteStatus.notRun;

    return GlassCard(
      child: CupertinoListTile(
        backgroundColor: const Color(0x00000000),
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        leading: glassIcon(v.symbol, size: 28, color: v.color),
        title: Text(
          site.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: StanHandelTheme.body.copyWith(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(site.url,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: StanHandelTheme.bodySmall),
            const SizedBox(height: 2),
            Text(
              v.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StanHandelTheme.bodySmall
                  .copyWith(color: v.color, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AdaptiveIconButton(
              symbol: canRerun ? 'arrow.clockwise' : 'play.fill',
              tint: StanHandelTheme.primary,
              size: 40,
              onPressed: () => _run(context),
            ),
            const SizedBox(width: 4),
            AdaptiveIconButton(
              symbol: 'ellipsis',
              iconColor: StanHandelTheme.primary,
              size: 40,
              onPressed: () => _showActions(context),
            ),
          ],
        ),
        onTap: () => _run(context),
      ),
    );
  }

  void _showActions(BuildContext context) {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: Text(site.displayName),
        actions: [
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.of(sheetContext).pop();
              _delete(context);
            },
            child: Text(LocaleKeys.sites_actions_delete.tr()),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(sheetContext).pop(),
          child: Text(LocaleKeys.sites_actions_cancel.tr()),
        ),
      ),
    );
  }

  void _run(BuildContext context) {
    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => SiteRunPage(site: site, objectBox: objectBox),
      ),
    );
  }

  void _delete(BuildContext context) {
    objectBox.replaceLeadsForSite(site.url, const []);
    objectBox.sites.remove(site.id);
  }
}

class _SiteFormResult {
  const _SiteFormResult(this.url, this.label);
  final String url;
  final String label;
}

class _SiteFormDialog extends StatefulWidget {
  const _SiteFormDialog();

  @override
  State<_SiteFormDialog> createState() => _SiteFormDialogState();
}

class _SiteFormDialogState extends State<_SiteFormDialog> {
  final _urlController = TextEditingController();
  final _labelController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _urlController.dispose();
    _labelController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_urlController.text.trim().isEmpty) {
      setState(() => _error = LocaleKeys.sites_addDialog_urlError.tr());
      return;
    }
    Navigator.of(context).pop(
      _SiteFormResult(
        _urlController.text,
        _labelController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoAlertDialog(
      title: Text(LocaleKeys.sites_addDialog_title.tr()),
      content: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupertinoTextField(
              controller: _urlController,
              keyboardType: TextInputType.url,
              autofocus: true,
              placeholder: LocaleKeys.sites_addDialog_urlPlaceholder.tr(),
              prefix: const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(CupertinoIcons.globe, size: 18),
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: CupertinoColors.destructiveRed,
                    fontSize: 12,
                  ),
                ),
              ),
            const SizedBox(height: 10),
            CupertinoTextField(
              controller: _labelController,
              placeholder: LocaleKeys.sites_addDialog_labelPlaceholder.tr(),
              prefix: const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(CupertinoIcons.tag, size: 18),
              ),
            ),
          ],
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(LocaleKeys.sites_addDialog_cancel.tr()),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: _submit,
          child: Text(LocaleKeys.sites_addDialog_add.tr()),
        ),
      ],
    );
  }
}

