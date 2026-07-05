import 'package:flutter/material.dart';
import 'package:genui/genui.dart';

import '../models/agent_models.dart';

/// Bridges the scraping agent to the [genui](https://pub.dev/packages/genui)
/// framework.
///
/// When the agent decides that user input would help (an ambiguous goal or a
/// possible pivot), it produces an [AgentDecision]. This prompter renders that
/// decision as a **generative UI surface** using genui's A2UI engine: it builds
/// A2UI messages describing a small UI (a question plus a button per option),
/// feeds them to a [SurfaceController], and renders the result with [Surface].
///
/// User taps are delivered back through [onSelected] so the host can pivot the
/// agent (re-run with a new query, a new start URL, or a broader search).
class GenUiPrompter {
  GenUiPrompter() {
    _controller = SurfaceController(
      catalogs: [BasicCatalogItems.asNoAssetCatalog()],
    );
  }

  static const String _surfaceId = 'agent_decision';

  late final SurfaceController _controller;

  /// The options currently on screen, indexed by their button event name.
  List<AgentOption> _options = const [];

  /// Called when the user picks one of the offered options.
  void Function(AgentOption option)? onSelected;

  /// Whether a decision surface is currently being shown.
  bool get hasSurface => _options.isNotEmpty;

  /// The widget that renders the current genui surface.
  ///
  /// genui's basic catalog is built from Material components, so the surface is
  /// wrapped in a transparent [Material] to satisfy them while the rest of the
  /// app runs on [CupertinoApp].
  Widget build() {
    return Material(
      type: MaterialType.transparency,
      child: Surface(
        surfaceContext: _controller.contextFor(_surfaceId),
        actionDelegate: _DecisionActionDelegate(_handleAction),
        defaultBuilder: (_) => const SizedBox.shrink(),
      ),
    );
  }

  /// Generates and shows the UI for [decision].
  void present(AgentDecision decision) {
    _options = decision.options;

    // A fresh surface each time keeps the component ids simple.
    _controller.handleMessage(
      DeleteSurface(surfaceId: _surfaceId),
    );
    _controller.handleMessage(
      A2uiMessage.fromJson({
        'version': 'v0.9',
        'createSurface': {
          'surfaceId': _surfaceId,
          'catalogId': basicCatalogId,
          'sendDataModel': false,
        },
      }),
    );
    _controller.handleMessage(
      A2uiMessage.fromJson({
        'version': 'v0.9',
        'updateComponents': {
          'surfaceId': _surfaceId,
          'components': _buildComponents(decision),
        },
      }),
    );
  }

  /// Removes the current surface.
  void clear() {
    if (_options.isEmpty) return;
    _options = const [];
    _controller.handleMessage(DeleteSurface(surfaceId: _surfaceId));
  }

  List<Map<String, Object?>> _buildComponents(AgentDecision decision) {
    final components = <Map<String, Object?>>[];
    final rootChildren = <String>[];

    // Title.
    components.add({
      'id': 'title',
      'component': 'Text',
      'text': decision.question,
      'variant': 'h4',
    });
    rootChildren.add('title');

    // Optional subtitle.
    if (decision.subtitle != null && decision.subtitle!.isNotEmpty) {
      components.add({
        'id': 'subtitle',
        'component': 'Text',
        'text': decision.subtitle!,
        'variant': 'caption',
      });
      rootChildren.add('subtitle');
    }

    // One button (with a text child) per option.
    for (var i = 0; i < decision.options.length; i++) {
      final option = decision.options[i];
      final textId = 'optText_$i';
      final buttonId = 'opt_$i';

      components.add({
        'id': textId,
        'component': 'Text',
        'text': option.label,
      });
      components.add({
        'id': buttonId,
        'component': 'Button',
        'child': textId,
        'variant': i == 0 ? 'primary' : 'borderless',
        'action': {
          'event': {'name': buttonId},
        },
      });
      rootChildren.add(buttonId);
    }

    // Root column wrapping everything.
    components.add({
      'id': 'root',
      'component': 'Column',
      'children': rootChildren,
    });

    return components;
  }

  void _handleAction(String eventName) {
    final index = int.tryParse(eventName.replaceFirst('opt_', ''));
    if (index == null || index < 0 || index >= _options.length) return;
    onSelected?.call(_options[index]);
  }

  void dispose() {
    _controller.dispose();
  }
}

/// Routes genui button presses to a simple callback.
class _DecisionActionDelegate implements ActionDelegate {
  _DecisionActionDelegate(this._onAction);

  final void Function(String eventName) _onAction;

  @override
  bool handleEvent(
    BuildContext context,
    UiEvent event,
    SurfaceContext genUiContext,
    Widget Function(SurfaceDefinition, Catalog, String, DataContext) buildWidget,
  ) {
    if (event is UserActionEvent) {
      _onAction(event.name);
      return true; // handled
    }
    return false;
  }
}

