import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../generated/locale_keys.g.dart';
import '../models/entities.dart';
import '../services/object_box.dart';
import '../theme.dart';
import '../widgets/native_glass.dart';
import '../widgets/responsive.dart';
import '../widgets/shared.dart';

/// Aggregates every lead found across all site runs into one searchable,
/// strongest-first list.
class LeadsPage extends StatefulWidget {
  const LeadsPage({super.key, required this.objectBox});

  final ObjectBox objectBox;

  @override
  State<LeadsPage> createState() => _LeadsPageState();
}

class _LeadsPageState extends State<LeadsPage> {
  String _filter = '';
  final bool _contactsOnly = false;

  @override
  Widget build(BuildContext context) {
    final topInset = navContentInset(context);
    return CupertinoPageScaffold(
      backgroundColor: Colors.transparent,

      child: StreamBuilder<List<LeadEntity>>(
        stream: widget.objectBox.watchLeads(),
        builder: (context, snapshot) {
          final all = snapshot.data ?? const [];
          if (all.isEmpty) {
            return Padding(
              padding: EdgeInsets.only(top: topInset),
              child: EmptyState(
                symbol: 'tray',
                title: LocaleKeys.leads_empty_title.tr(),
                message: LocaleKeys.leads_empty_message.tr(),
              ),
            );
          }

          final query = _filter.toLowerCase();
          final leads = all.where((l) {
            if (_contactsOnly && !l.hasContact) return false;
            if (query.isEmpty) return true;
            return l.company.toLowerCase().contains(query) ||
                l.what.toLowerCase().contains(query) ||
                l.productsRaw.toLowerCase().contains(query) ||
                l.industriesRaw.toLowerCase().contains(query);
          }).toList();

          return Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(12, topInset, 12, 4),
                child: ContentWidthConstraint(
                  child: CupertinoSearchTextField(
                    onChanged: (v) => setState(() => _filter = v),
                    placeholder: LocaleKeys.leads_filter_placeholder.tr(),
                    backgroundColor:
                        CupertinoColors.white.withValues(alpha: 0.5),
                    style: StanHandelTheme.body,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: ContentWidthConstraint(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      LocaleKeys.leads_count.tr(namedArgs: {
                        'shown': leads.length.toString(),
                        'total': all.length.toString(),
                      }),
                      style: StanHandelTheme.bodySmall,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: leads.isEmpty
                    ? EmptyState(
                        symbol: 'magnifyingglass',
                        title: LocaleKeys.leads_noMatches_title.tr(),
                        message: LocaleKeys.leads_noMatches_message.tr(),
                      )
                    : ContentWidthConstraint(
                        child: ListView.separated(
                          padding: EdgeInsets.fromLTRB(
                              12, 4, 12, context.bottomBarInset),
                          itemCount: leads.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final lead = leads[index];
                            return LeadCard(
                              lead: LeadCardData.fromEntity(
                                lead,
                                source: _hostOf(lead.siteUrl),
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _hostOf(String url) {
    final host = Uri.tryParse(url)?.host ?? url;
    return host.startsWith('www.') ? host.substring(4) : host;
  }
}
