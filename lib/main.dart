import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import 'generated/locale_keys.g.dart';
import 'pages/leads_page.dart';
import 'pages/outreach_page.dart';
import 'pages/settings_page.dart';
import 'pages/sites_page.dart';
import 'services/ai/ai_provider_factory.dart';
import 'services/object_box.dart';
import 'theme.dart';
import 'widgets/adaptive.dart';
import 'widgets/native_glass.dart';
import 'widgets/responsive.dart';

late ObjectBox objectBox;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EasyLocalization.ensureInitialized();
  // Optional cloud AI: safe to attempt without config — stays offline-only if
  // Firebase isn't set up.
  await AiProviderFactory.initFirebase();
  objectBox = await ObjectBox.open();
  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('pl')],
      path: 'assets/translations',
      fallbackLocale: const Locale('pl'),
      child: LocalAiWebScrapperApp(objectBox: objectBox),
    ),
  );
}

class LocalAiWebScrapperApp extends StatelessWidget {
  const LocalAiWebScrapperApp({super.key, required this.objectBox});

  final ObjectBox objectBox;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: LocaleKeys.app_title.tr(),
      debugShowCheckedModeBanner: false,
      theme: StanHandelTheme.light(),
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      home: HomeShell(objectBox: objectBox),
    );
  }
}

/// The app shell: a Liquid Glass tab bar (from `flutter_glass_morphism`)
/// floating over the ambient background.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.objectBox});

  final ObjectBox objectBox;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;

  List<GlassTabItem> get _tabs => [
        GlassTabItem(label: LocaleKeys.nav_sites.tr(), icon: const GlassSymbol('list.bullet')),
        GlassTabItem(label: LocaleKeys.nav_leads.tr(), icon: const GlassSymbol('square.stack.3d.up')),
        GlassTabItem(label: LocaleKeys.nav_outreach.tr(), icon: const GlassSymbol('paperplane')),
        GlassTabItem(label: LocaleKeys.nav_settings.tr(), icon: const GlassSymbol('slider.horizontal.3')),
      ];

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      SitesPage(objectBox: widget.objectBox),
      LeadsPage(objectBox: widget.objectBox),
      OutreachPage(objectBox: widget.objectBox),
      SettingsPage(objectBox: widget.objectBox),
    ];

    final content = IndexedStack(index: _currentIndex, children: pages);
    final useRail = context.useSideNavigation;

    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: useRail
            ? _DesktopLayout(
                currentIndex: _currentIndex,
                onTap: (value) => setState(() => _currentIndex = value),
                tabs: _tabs,
                content: content,
              )
            : _MobileLayout(
                currentIndex: _currentIndex,
                onTap: (value) => setState(() => _currentIndex = value),
                tabs: _tabs,
                content: content,
              ),
      ),
    );
  }
}

/// Wide-screen layout (macOS / Windows / large windows): a persistent glass
/// side navigation rail alongside the active page.
class _DesktopLayout extends StatelessWidget {
  const _DesktopLayout({
    required this.currentIndex,
    required this.onTap,
    required this.tabs,
    required this.content,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<GlassTabItem> tabs;
  final Widget content;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AdaptiveNavigationRail(
          header: LocaleKeys.app_name.tr(),
          currentIndex: currentIndex,
          onTap: onTap,
          items: tabs,
        ),
        Expanded(child: content),
      ],
    );
  }
}

/// Phone layout: a floating glass tab bar over the active page.
class _MobileLayout extends StatelessWidget {
  const _MobileLayout({
    required this.currentIndex,
    required this.onTap,
    required this.tabs,
    required this.content,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<GlassTabItem> tabs;
  final Widget content;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        content,
        Positioned(
          left: 16,
          right: 16,
          bottom: 0,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AdaptiveTabBar(
                currentIndex: currentIndex,
                onTap: onTap,
                items: tabs,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
