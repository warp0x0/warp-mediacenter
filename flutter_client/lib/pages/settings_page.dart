import 'dart:async';

import 'package:dpad/dpad.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import '../api/api_client.dart';
import '../api/catalog_constants.dart';
import '../models/auth.dart';
import '../models/catalog.dart';
import '../navigation/after_frame.dart';
import '../navigation/focus_grid.dart';
import '../navigation/tab_bar_focus_registry.dart';
import '../models/plugin.dart';
import '../providers/catalog_provider.dart';
import '../providers/plugin_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/subtitle_preferences_provider.dart';
import '../theme/warp_tokens.dart';
import '../widgets/settings/plugin_settings_panel.dart';
import '../widgets/settings/plugins_panel.dart';
import '../widgets/shared/dpad_controls.dart';
import '../widgets/shared/modal_focus_restore.dart';
import '../widgets/shared/tv_modal_chrome_scale.dart';

// Settings API key names (must match backend)
const _kTmdbApiKey = 'tmdb_api_key';
const _kTraktClientId = 'trakt_client_id';
const _kTraktClientSecret = 'trakt_client_secret';
const _kDebridClientId = 'realdebrid_client_id';
const _kDebridClientSecret = 'realdebrid_client_secret';
const _kTorrentApiUrl = 'torrent_api_url';
const _kTorrentApiKey = 'torrent_api_key';

bool _isTvScaled(BuildContext context) {
  final media = MediaQuery.of(context);
  final view = View.maybeOf(context);
  if (view == null || media.size.width <= 0) return false;
  final logicalViewportWidth = view.physicalSize.width / view.devicePixelRatio;
  return media.size.width > logicalViewportWidth * 1.2;
}

/// How long the scroll that reveals a newly focused control should take.
///
/// Zero on TV. The reveal runs on every single D-pad press, concurrently with
/// the focus repaint, and an animated scroll on TV hardware is the difference
/// between a press landing immediately and a press that visibly catches up.
/// Jumping is not a downgrade here: the item is already adjacent, so there is
/// no spatial context for the animation to convey.
Duration _settingsFocusDuration(BuildContext context) =>
    _isTvScaled(context) ? Duration.zero : const Duration(milliseconds: 160);

Duration _settingsScrollDuration(BuildContext context) => _isTvScaled(context)
    ? const Duration(milliseconds: 150)
    : const Duration(milliseconds: 240);

bool _focusSettingsNode(BuildContext context, FocusNode node) {
  final focused = Dpad.of(context).requestFocus(node);
  // afterNextFrame, not addPostFrameCallback: a remote keypress dirties
  // nothing, so with no frame pending a bare post-frame callback simply never
  // runs and the newly focused control is never scrolled into view.
  afterNextFrame((_) {
    if (!node.hasFocus) return;
    final nodeContext = node.context;
    if (nodeContext == null) return;
    Scrollable.ensureVisible(
      nodeContext,
      alignment: 0.12,
      duration: _settingsFocusDuration(nodeContext),
      curve: Curves.easeOutCubic,
      alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
    );
  });
  return focused;
}

// ─────────────────────────────────────────────────────────────────────────────
// SettingsPage — mirrors Tauri SettingsPage.tsx:
//   sidebar (header + nav + footer) + content header + scrollable body
// ─────────────────────────────────────────────────────────────────────────────

enum _SettingsSection {
  auth,
  providers,
  apiKeys,
  connection,
  subtitles,
  catalog,
  general,
  plugins,
}

enum _SectionKind {
  /// One of the panels compiled into the app.
  builtin,

  /// The Plugins browser — categories, install, enable/disable.
  pluginList,

  /// A page owned by an installed plugin, rendered from its schema.
  pluginConfig,
}

/// A sidebar entry.
///
/// This used to be a `const` list keyed by an enum, which works only while every
/// section is known at compile time.  Plugin pages appear and disappear as
/// plugins are installed, so the list is now built per frame and identified by
/// string id ('auth', 'plugins', 'plugin:simkl-tracker').
@immutable
class _SectionMeta {
  final String id;
  final IconData icon;
  final String label;
  final String description;
  final _SectionKind kind;

  /// Set when [kind] is [_SectionKind.builtin].
  final _SettingsSection? builtin;

  /// Set when [kind] is [_SectionKind.pluginConfig].
  final String? pluginId;

  const _SectionMeta(
    this.id,
    this.icon,
    this.label,
    this.description, {
    this.kind = _SectionKind.builtin,
    this.builtin,
    this.pluginId,
  });
}

const _builtinSections = [
  _SectionMeta(
    'auth',
    Icons.shield_outlined,
    'Authentication',
    'Trakt & Real Debrid accounts',
    builtin: _SettingsSection.auth,
  ),
  _SectionMeta(
    'providers',
    Icons.bolt_outlined,
    'Providers',
    'Service connection status',
    builtin: _SettingsSection.providers,
  ),
  _SectionMeta(
    'apiKeys',
    Icons.key_outlined,
    'API Keys',
    'TMDb and provider keys',
    builtin: _SettingsSection.apiKeys,
  ),
  _SectionMeta(
    'connection',
    Icons.dns_outlined,
    'Connection',
    'Backend server settings',
    builtin: _SettingsSection.connection,
  ),
  _SectionMeta(
    'subtitles',
    Icons.subtitles_outlined,
    'Subtitles',
    'Language preference',
    builtin: _SettingsSection.subtitles,
  ),
  _SectionMeta(
    'catalog',
    Icons.grid_view_outlined,
    'Catalog',
    'Content sources & widgets',
    builtin: _SettingsSection.catalog,
  ),
  _SectionMeta(
    'plugins',
    Icons.extension_outlined,
    'Plugins',
    'Trackers, providers & skins',
    kind: _SectionKind.pluginList,
    builtin: _SettingsSection.plugins,
  ),
  _SectionMeta(
    'general',
    Icons.tune_outlined,
    'General',
    'App preferences',
    builtin: _SettingsSection.general,
  ),
];

/// Maps a Material icon name from a plugin manifest onto an actual icon.
///
/// Deliberately a small allowlist rather than a lookup by name: resolving
/// arbitrary strings to icons needs the full icon table retained at runtime,
/// which defeats tree-shaking and bloats the build.
IconData _pluginIcon(String? name) => switch (name) {
  'sync_outlined' => Icons.sync_outlined,
  'favorite_outline' => Icons.favorite_outline,
  'movie_outlined' => Icons.movie_outlined,
  'live_tv_outlined' => Icons.live_tv_outlined,
  'cloud_outlined' => Icons.cloud_outlined,
  'palette_outlined' => Icons.palette_outlined,
  'science_outlined' => Icons.science_outlined,
  'bookmark_outline' => Icons.bookmark_outline,
  // Catalog plugins
  'grid_view_outlined' => Icons.grid_view_outlined,
  'explore_outlined' => Icons.explore_outlined,
  'local_movies_outlined' => Icons.local_movies_outlined,
  'list_alt_outlined' => Icons.list_alt_outlined,
  _ => Icons.extension_outlined,
};

/// How each plugin category is named in the sidebar.
///
/// Plural for catalog because one plugin publishes many lists; singular
/// elsewhere because a plugin is one tracker, one provider, one skin.
const _pluginSectionSuffix = <String, String>{
  'tracker': 'Tracker',
  'catalog': 'Catalogs',
  'provider': 'Provider',
  'skin': 'Skin',
};

/// Sidebar label for a plugin's own settings page: `<service>-<Kind>`.
///
/// A plugin is suffixed with its kind — "Simkl-Tracker", "Simkl-Catalogs" — so
/// the entry says what the plugin *is* rather than just carrying a brand name,
/// which reads as ambiguous sitting between built-ins like Catalog and
/// Connection. It also disambiguates one service shipping several plugins: with
/// both installed, Simkl appears once as a tracker and once as a catalog.
///
/// Derived from the plugin's declared category, so every plugin gets it without
/// the host knowing anything about the particular one.
///
/// Any kind word already trailing the plugin's own name is stripped first, so
/// "Simkl Catalogs" becomes "Simkl-Catalogs" rather than
/// "Simkl Catalogs-Catalogs" — the plugin names itself however it likes and the
/// sidebar still reads consistently.
String _pluginSectionLabel(PluginSummary plugin) {
  final suffix = _pluginSectionSuffix[plugin.category];
  if (suffix == null) return plugin.name;

  // Category ids are plain lowercase words, so they need no regex escaping.
  final trailingKind = RegExp(
    r'[\s\-_]*' + plugin.category + r's?$',
    caseSensitive: false,
  );
  final service = plugin.name.replaceAll(trailingKind, '').trim();

  return service.isEmpty ? suffix : '$service-$suffix';
}

/// Builtins plus one page per installed plugin that declares a settings UI.
///
/// Plugin pages sit directly after the Plugins browser, so the browser and the
/// pages it manages read as one group in the sidebar.
List<_SectionMeta> _buildSections(List<PluginSummary> plugins) {
  if (plugins.isEmpty) return _builtinSections;

  final insertAt = _builtinSections.indexWhere((s) => s.id == 'plugins') + 1;
  return [
    ..._builtinSections.take(insertAt),
    for (final plugin in plugins)
      _SectionMeta(
        'plugin:${plugin.pluginId}',
        _pluginIcon(plugin.icon),
        _pluginSectionLabel(plugin),
        plugin.description ?? '${plugin.category} plugin',
        kind: _SectionKind.pluginConfig,
        pluginId: plugin.pluginId,
      ),
    ..._builtinSections.skip(insertAt),
  ];
}

// ─────────────────────────────────────────────────────────────────────────────
// _FocusPool — keyed FocusNode storage for the settings page.
//
// Focus nodes used to be pre-allocated in initState against fixed-length lists,
// which works only while the set of sections is a compile-time constant.  Plugin
// pages are discovered at runtime, so the nodes have to be created on demand and
// reaped when their widgets go away.
//
// Three invariants keep D-pad traversal from breaking:
//   1. Nodes are only ever created inside build()/panel builders via `of()` —
//      never inside a direction callback, where creating one mid-traversal would
//      hand focus to a node that has no widget yet.
//   2. `retainOnly` runs post-frame only, and never disposes the node that
//      currently holds focus — disposing the focused node drops focus to nowhere
//      and the remote stops responding.
//   3. Any handler that indexes the section list clamps to the list it captured
//      for that frame, since the list can shrink between a keypress and its
//      callback.
// ─────────────────────────────────────────────────────────────────────────────

class _FocusPool {
  final Map<String, FocusNode> _nodes = {};

  FocusNode of(String key) =>
      _nodes.putIfAbsent(key, () => FocusNode(debugLabel: 'Settings/$key'));

  bool has(String key) => _nodes.containsKey(key);

  /// Dispose nodes whose keys are no longer live.  Call from a post-frame
  /// callback so no in-flight traversal is holding one.
  void retainOnly(Set<String> keys) {
    final focused = FocusManager.instance.primaryFocus;
    for (final key in _nodes.keys.toList()) {
      if (keys.contains(key)) continue;
      final node = _nodes[key];
      // Leave the focused node alone; it gets reaped on a later pass once
      // focus has moved somewhere that still exists.
      if (node == null || identical(node, focused)) continue;
      _nodes.remove(key)!.dispose();
    }
  }

  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    _nodes.clear();
  }
}

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage>
    with WidgetsBindingObserver {
  String _sectionId = 'auth';
  final _pool = _FocusPool();
  late final List<_ApiKeyFocus> _apiKeyFocusNodes;
  final _contentScrollController = ScrollController();
  FocusNode? _lastSettingsFocus;
  bool _appActive = true;

  /// The section list as of the last build.
  ///
  /// Direction callbacks fire after the frame that produced them, and the list
  /// can shrink in between (a plugin uninstalled from another device, a failed
  /// refresh).  Every handler indexes *this* snapshot and clamps, rather than
  /// recomputing and risking an index that no longer means what it did.
  List<_SectionMeta> _sections = _builtinSections;

  _SectionMeta get _currentSection => _sections.firstWhere(
    (s) => s.id == _sectionId,
    orElse: () => _sections.first,
  );

  // Every focus node on this page resolves through the pool.  The getters keep
  // the original names so call sites read the same as before.
  List<FocusNode> get _sidebarFocusNodes => [
    for (final section in _sections) _pool.of('sidebar:${section.id}'),
  ];
  FocusNode get _scrollRailFocusNode => _pool.of('scrollRail');
  FocusNode get _traktFocusNode => _pool.of('auth:trakt');
  FocusNode get _debridFocusNode => _pool.of('auth:debrid');
  FocusNode get _connectionFieldFocusNode => _pool.of('connection:field');
  FocusNode get _connectionWrapperFocusNode => _pool.of('connection:wrapper');
  FocusNode get _connectionTestFocusNode => _pool.of('connection:test');
  FocusNode get _connectionSaveFocusNode => _pool.of('connection:save');
  // Catalog panel draft, owned here so the focus keys and the widget tree are
  // built from one list.  See `_catalogRows`.
  String _catalogMediaTab = 'movies';
  bool _catalogInitialized = false;
  List<WidgetConfig> _catalogMovies = List.of(kDefaultMovieWidgets);
  List<WidgetConfig> _catalogShows = List.of(kDefaultShowWidgets);

  static const _apiKeySpecs = [
    (label: 'API Key', settingKey: _kTmdbApiKey, obscure: true),
    (label: 'Client ID', settingKey: _kTraktClientId, obscure: true),
    (label: 'Client Secret', settingKey: _kTraktClientSecret, obscure: true),
    (label: 'Client ID', settingKey: _kDebridClientId, obscure: true),
    (label: 'Client Secret', settingKey: _kDebridClientSecret, obscure: true),
    (label: 'API URL', settingKey: _kTorrentApiUrl, obscure: false),
    (label: 'API Key', settingKey: _kTorrentApiKey, obscure: true),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(_rememberSettingsFocus);
    // The API-key list is a compile-time constant, so these views can be built
    // once.  They no longer own their nodes — the pool does.
    _apiKeyFocusNodes = [
      for (final spec in _apiKeySpecs) _ApiKeyFocus(_pool, spec.settingKey),
    ];
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_rememberSettingsFocus);
    WidgetsBinding.instance.removeObserver(this);
    _contentScrollController.dispose();
    _pool.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    if (_appActive) {
      afterNextFrame((_) {
        final node = _lastSettingsFocus;
        if (mounted && node?.context != null) {
          _focusSettingsNode(context, node!);
        }
      });
    }
  }

  void _rememberSettingsFocus() {
    if (!_appActive || !mounted) return;
    final node = FocusManager.instance.primaryFocus;
    final nodeContext = node?.context;
    if (node == null || node is FocusScopeNode || nodeContext == null) return;
    final pageBox = context.findRenderObject();
    final focusBox = nodeContext.findRenderObject();
    if (pageBox == null || focusBox == null) return;
    var current = focusBox.parent;
    while (current != null) {
      if (identical(current, pageBox)) {
        _lastSettingsFocus = node;
        return;
      }
      current = current.parent;
    }
  }

  void _selectSection(String sectionId) {
    setState(() => _sectionId = sectionId);
    if (_contentScrollController.hasClients) {
      _contentScrollController.jumpTo(0);
    }
  }

  /// Reconcile the pool with what is actually on screen.
  ///
  /// Runs post-frame so nothing mid-traversal is holding a node about to be
  /// disposed, and only ever reaps keys outside the live set — the sidebar, the
  /// scroll rail, and the content of the section currently displayed.
  void _reapFocusNodes() {
    if (!mounted) return;
    final live = <String>{
      'scrollRail',
      for (final section in _sections) 'sidebar:${section.id}',
      ..._contentKeysFor(_currentSection),
    };
    _pool.retainOnly(live);
  }

  /// Focus keys for a section's content, in render order.
  List<String> _contentKeysFor(_SectionMeta section) {
    switch (section.kind) {
      case _SectionKind.pluginList:
        final categories =
            ref.read(pluginCategoriesProvider).asData?.value ?? [];
        return [
          for (final category in categories) ...[
            'plugins:${category.id}:install',
            for (final plugin in category.installed) ...[
              'plugins:${category.id}:remove:${plugin.pluginId}',
              'plugins:${category.id}:row:${plugin.pluginId}',
            ],
          ],
        ];

      case _SectionKind.pluginConfig:
        final pluginId = section.pluginId;
        if (pluginId == null) return const [];
        // While the schema is in flight there are no content nodes yet;
        // _focusContentEntry falls through to the scroll rail, so entering the
        // panel early parks focus somewhere real instead of nowhere.
        final schema = ref
            .read(pluginSettingsSchemaProvider(pluginId))
            .asData
            ?.value;
        if (schema == null) return const [];
        return [for (final row in _pluginConfigRows(section)) ...row];

      case _SectionKind.builtin:
        return switch (section.builtin) {
          _SettingsSection.auth => ['auth:trakt', 'auth:debrid'],
          _SettingsSection.apiKeys => [
            for (final spec in _apiKeySpecs) ...[
              'apikey:${spec.settingKey}:wrapper',
              'apikey:${spec.settingKey}:visibility',
              'apikey:${spec.settingKey}:field',
              'apikey:${spec.settingKey}:save',
            ],
          ],
          _SettingsSection.connection => [
            'connection:wrapper',
            'connection:field',
            'connection:test',
            'connection:save',
          ],
          _SettingsSection.subtitles => [
            for (final option in subtitleLanguageOptions)
              'subtitles:language:${option.code}',
          ],
          // Derived from the same rows model the panel renders from, so adding
          // or removing a row keeps the key set exact.
          _SettingsSection.catalog => [
            for (final row in _catalogRows()) ...row,
          ],
          _ => const <String>[],
        };
    }
  }

  // Only the 1st sidebar entry needs an Up override (-> Settings tab pill).
  // Every other sidebar entry's Up/Down is plain default beam nav within
  // the vertical list, and Right into the content panel is plain default
  // beam nav too — no other overrides needed on this page.
  bool _firstNavItemUp(TraversalDirection d) {
    if (d != TraversalDirection.up) return false;
    final tab = ref.read(tabBarFocusRegistryProvider).forRoute('/settings');
    if (tab == null) return false;
    _focusSettingsNode(context, tab);
    return true;
  }

  bool _sidebarDirection(int index, TraversalDirection direction) {
    // Clamp against the snapshot this frame was built from — the list may have
    // shrunk between the keypress and this callback.
    final sections = _sections;
    if (sections.isEmpty) return false;
    final i = index.clamp(0, sections.length - 1);

    if (direction == TraversalDirection.up) {
      if (i == 0) return _firstNavItemUp(direction);
      _focusSettingsNode(context, _pool.of('sidebar:${sections[i - 1].id}'));
      return true;
    }
    if (direction == TraversalDirection.down) {
      if (i < sections.length - 1) {
        _focusSettingsNode(context, _pool.of('sidebar:${sections[i + 1].id}'));
      }
      return true;
    }
    if (direction == TraversalDirection.right) {
      _focusContentEntry(sections[i]);
      return true;
    }
    if (direction == TraversalDirection.left) return true;
    return false;
  }

  bool _focusSidebar([_SectionMeta? section]) {
    final target = section ?? _currentSection;
    if (!_sections.any((s) => s.id == target.id)) return false;
    _focusSettingsNode(context, _pool.of('sidebar:${target.id}'));
    return true;
  }

  bool _focusScrollRail() {
    _focusSettingsNode(context, _scrollRailFocusNode);
    return true;
  }

  bool _focusMounted(FocusNode node) {
    if (node.context == null) return false;
    _focusSettingsNode(context, node);
    return true;
  }

  List<FocusNode> _contentNodesFor(_SectionMeta section) {
    // The hand-built panels keep their original traversal order, including the
    // per-row visibility toggle that only some API-key fields have.
    if (section.builtin == _SettingsSection.apiKeys) {
      return [
        for (final nodes in _apiKeyFocusNodes) ...[
          nodes.wrapper,
          if (nodes.hasVisibility) nodes.visibility,
          nodes.save,
        ],
      ];
    }
    if (section.builtin == _SettingsSection.connection) {
      return [
        _connectionWrapperFocusNode,
        _connectionTestFocusNode,
        _connectionSaveFocusNode,
      ];
    }
    return [for (final key in _contentKeysFor(section)) _pool.of(key)];
  }

  bool _focusContentEntry([_SectionMeta? section]) {
    final target = section ?? _currentSection;
    for (final node in _contentNodesFor(target)) {
      if (_focusMounted(node)) return true;
    }
    return _focusScrollRail();
  }

  bool _focusNearestContentToRail() {
    final nodes = _contentNodesFor(
      _currentSection,
    ).where((node) => node.context != null).toList();
    if (nodes.isEmpty) return _focusSidebar();

    final railContext = _scrollRailFocusNode.context;
    final railBox = railContext?.findRenderObject();
    final railCenter = railBox is RenderBox && railBox.hasSize
        ? railBox.localToGlobal(railBox.size.center(Offset.zero)).dy
        : MediaQuery.sizeOf(context).height / 2;

    FocusNode? best;
    double bestDistance = double.infinity;
    double bestX = double.negativeInfinity;
    for (final node in nodes) {
      final nodeContext = node.context;
      if (nodeContext == null) continue;
      final box = nodeContext.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      final center = box.localToGlobal(box.size.center(Offset.zero));
      final distance = (center.dy - railCenter).abs();
      if (distance < bestDistance - 0.5 ||
          ((distance - bestDistance).abs() <= 0.5 && center.dx > bestX)) {
        best = node;
        bestDistance = distance;
        bestX = center.dx;
      }
    }
    return best == null ? _focusSidebar() : _focusMounted(best);
  }

  void _scrollSettingsBody(double direction) {
    if (!_contentScrollController.hasClients) return;
    final position = _contentScrollController.position;
    final viewport = position.viewportDimension;
    final next = (position.pixels + viewport * 0.85 * direction).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    position.animateTo(
      next,
      duration: _settingsScrollDuration(context),
      curve: Curves.easeOutCubic,
    );
  }

  /// Direction handler for a plugin-rendered control.
  ///
  /// Plugin panels do not know the page layout, so the host supplies the two
  /// moves that leave the panel — Left back to the sidebar, Right to the scroll
  /// rail — and lets default beam navigation handle Up/Down within the content.
  ///
  /// One pair of keys is the exception: a plugin row in [PluginsPanel] has two
  /// side-by-side buttons (delete, then the enable toggle) sharing a single
  /// content "slot" in [_contentKeysFor]. Blanket-routing Right straight to the
  /// scroll rail from *any* key skips over the toggle entirely — Right from the
  /// delete button must reach its sibling toggle first, and Left from the
  /// toggle must reach back to delete, before either falls through to the
  /// sidebar/scroll-rail edges.
  DpadDirectionCallback? _pluginDirection(String key) {
    const removeMarker = ':remove:';
    const toggleMarker = ':row:';
    String? siblingKey;
    if (key.contains(removeMarker)) {
      siblingKey = key.replaceFirst(removeMarker, toggleMarker);
    } else if (key.contains(toggleMarker)) {
      siblingKey = key.replaceFirst(toggleMarker, removeMarker);
    }
    return (TraversalDirection direction) {
      if (siblingKey != null) {
        final isToggle = key.contains(toggleMarker);
        if (direction == TraversalDirection.right && !isToggle) {
          return _focusMounted(_pool.of(siblingKey));
        }
        if (direction == TraversalDirection.left && isToggle) {
          return _focusMounted(_pool.of(siblingKey));
        }
      }
      if (direction == TraversalDirection.left) return _focusSidebar();
      if (direction == TraversalDirection.right) return _focusScrollRail();
      return false;
    };
  }

  /// A plugin settings page laid out as focus rows, in on-screen order.
  ///
  /// Mirrors PluginSettingsPanel exactly: every declared field is its own row,
  /// and the Actions card — Save plus every `action_button` lifted out of
  /// whichever section declared it — is one final row whose buttons sit side
  /// by side in a Wrap. Traversal is derived from this rather than left to the
  /// dpad package's spatial guess, which was picking the scroll rail over the
  /// Actions buttons because the rail happened to be geometrically nearer.
  ///
  /// Both the traversal handler and [_contentKeysFor] read this one function,
  /// so the focus order cannot drift away from the rendered order.
  List<List<String>> _pluginConfigRows(_SectionMeta section) {
    final pluginId = section.pluginId;
    if (pluginId == null) return const [];
    final schema = ref
        .read(pluginSettingsSchemaProvider(pluginId))
        .asData
        ?.value;
    if (schema == null) return const [];

    final rows = <List<String>>[
      for (final s in schema.sections)
        for (final field in s.fields)
          if (field.type != PluginFieldType.info &&
              field.type != PluginFieldType.unknown &&
              field.type != PluginFieldType.actionButton)
            ['plugin:$pluginId:field:${field.id}'],
    ];

    final actionRow = <String>[
      if (schema.editableFields.isNotEmpty) 'plugin:$pluginId:save',
      for (final s in schema.sections)
        for (final field in s.fields)
          if (field.type == PluginFieldType.actionButton)
            'plugin:$pluginId:field:${field.id}',
    ];
    if (actionRow.isNotEmpty) rows.add(actionRow);
    return rows;
  }

  /// Deterministic traversal for any plugin's settings page.
  ///
  /// Being derived from the schema rather than hard-coded, every plugin gets the
  /// same behaviour whatever sections it declares. The resolver itself lives in
  /// `navigation/focus_grid.dart` and is shared with the Catalog panel.
  DpadDirectionCallback? _pluginConfigDirection(String key) {
    return (TraversalDirection direction) => resolveGridDirection(
      rows: _pluginConfigRows(_currentSection),
      key: key,
      direction: direction,
      focusFor: _pool.of,
      focusMounted: _focusMounted,
      onFocusLeft: _focusSidebar,
      onFocusRight: _focusScrollRail,
    );
  }

  List<List<String>> _subtitleRows() => [
    for (final option in subtitleLanguageOptions)
      ['subtitles:language:${option.code}'],
  ];

  DpadDirectionCallback? _subtitleDirection(String key) {
    return (TraversalDirection direction) => resolveGridDirection(
      rows: _subtitleRows(),
      key: key,
      direction: direction,
      focusFor: _pool.of,
      focusMounted: _focusMounted,
      onFocusLeft: _focusSidebar,
      onFocusRight: _focusScrollRail,
    );
  }

  // ── Catalog panel focus model ─────────────────────────────────────────────
  //
  // The drafts live here, on the page, rather than inside `_CatalogPanel`.
  // The page owns the focus keys, and rows are now variable-length: if the panel
  // privately owned the row count, `_contentKeysFor` and the widget tree could
  // disagree for a frame and `_reapFocusNodes` would dispose a node that is
  // still on screen — which reads to the user as the D-pad dying on that
  // control. One owner, no drift.

  List<WidgetConfig> get _catalogDraft =>
      _catalogMediaTab == 'movies' ? _catalogMovies : _catalogShows;

  /// Render order *and* traversal grid for the Catalog panel, from one function.
  ///
  /// Same contract as `_pluginConfigRows`: whatever this returns is what the
  /// panel draws and what the D-pad walks. Adding a row extends the grid with no
  /// further wiring, which is what makes variable-length rows navigable at all.
  List<List<String>> _catalogRows() {
    final count = _catalogDraft.length;
    return [
      ['catalog:movies', 'catalog:shows'],
      // Row 0 is the pinned Continue Watching row: it has no Configure or
      // Remove control, so it contributes nothing to the grid and the D-pad
      // steps straight over it.
      for (var i = kPinnedRowCount; i < count; i++)
        [
          'catalog:configure:$i',
          if (count > kPinnedRowCount) 'catalog:remove:$i',
        ],
      if (count < kMaxWidgets) ['catalog:addRow'],
      ['catalog:save', 'catalog:refresh'],
    ];
  }

  DpadDirectionCallback? _catalogDirection(String key) {
    return (TraversalDirection direction) => resolveGridDirection(
      rows: _catalogRows(),
      key: key,
      direction: direction,
      focusFor: _pool.of,
      focusMounted: _focusMounted,
      onFocusLeft: _focusSidebar,
      onFocusRight: _focusScrollRail,
    );
  }

  void _setCatalogMediaTab(String tab) {
    setState(() => _catalogMediaTab = tab);
  }

  void _replaceCatalogRow(int index, WidgetConfig config) {
    if (index < kPinnedRowCount) return;
    setState(() {
      final draft = List.of(_catalogDraft);
      if (index >= draft.length) return;
      draft[index] = config;
      _assignCatalogDraft(draft);
    });
  }

  void _addCatalogRow() {
    if (_catalogDraft.length >= kMaxWidgets) return;
    setState(() {
      final defaults = _catalogMediaTab == 'movies'
          ? kDefaultMovieWidgets
          : kDefaultShowWidgets;
      // Seed from the configurable defaults rather than duplicating the last
      // row, so a new row shows something different from the one above it.
      // The pinned row is skipped — adding a second Continue Watching would be
      // nonsense.
      final seeds = defaults.skip(kPinnedRowCount).toList();
      final draft = List.of(_catalogDraft)
        ..add(seeds[(_catalogDraft.length - kPinnedRowCount) % seeds.length]);
      _assignCatalogDraft(draft);
    });
  }

  /// Remove a row, then park focus somewhere that still exists.
  ///
  /// The removed row's nodes are disposed on the next reap, so leaving focus on
  /// them would strand the remote. Focus moves to the row that slid into this
  /// slot, or the last one when the tail was removed.
  void _removeCatalogRow(int index) {
    // The pinned row can never be removed, and removing the last configurable
    // row is allowed — a home page of just Continue Watching is a valid choice.
    if (index < kPinnedRowCount) return;
    if (_catalogDraft.length <= kPinnedRowCount) return;
    setState(() {
      final draft = List.of(_catalogDraft);
      if (index >= draft.length) return;
      draft.removeAt(index);
      _assignCatalogDraft(draft);
    });

    final remaining = _catalogDraft.length;
    final target = index >= remaining ? remaining - 1 : index;
    afterNextFrame((_) {
      if (!mounted) return;
      if (!_focusMounted(_pool.of('catalog:configure:$target'))) {
        _focusMounted(_pool.of('catalog:save'));
      }
    });
  }

  void _assignCatalogDraft(List<WidgetConfig> draft) {
    if (_catalogMediaTab == 'movies') {
      _catalogMovies = draft;
    } else {
      _catalogShows = draft;
    }
  }

  /// Adopt the server's saved rows, once.
  ///
  /// Called from `build` *before* the panel is constructed, so the real row
  /// names render in the same frame the config arrives. Doing this from inside
  /// the panel's own build — as it did originally — mutated the page one frame
  /// too late, so the panel showed the built-in defaults until some unrelated
  /// rebuild (pressing Save) happened to refresh it.
  void _syncCatalogFromServer(WidgetsConfigResponse response) {
    if (_catalogInitialized) return;
    _catalogInitialized = true;
    _catalogMovies = _usableDraft(response.movies, kDefaultMovieWidgets);
    _catalogShows = _usableDraft(response.shows, kDefaultShowWidgets);
  }

  /// Drop the local draft so the next build re-adopts the server's rows.
  void _reloadCatalogFromServer() {
    setState(() => _catalogInitialized = false);
  }

  List<WidgetConfig> _usableDraft(
    List<WidgetConfig> stored,
    List<WidgetConfig> fallback,
  ) {
    if (stored.length < kMinWidgets || stored.length > kMaxWidgets) {
      return withPinnedFirst(fallback);
    }
    return withPinnedFirst(stored);
  }

  Widget _buildSectionContent(_SectionMeta meta, WarpTokens t) {
    switch (meta.kind) {
      case _SectionKind.pluginList:
        return PluginsPanel(
          t: t,
          focusFor: _pool.of,
          directionFor: _pluginDirection,
        );

      case _SectionKind.pluginConfig:
        return PluginSettingsPanel(
          // Keyed so switching between two plugin pages rebuilds state rather
          // than carrying one plugin's pending edits onto another's form.
          key: ValueKey(meta.pluginId),
          pluginId: meta.pluginId!,
          t: t,
          focusFor: _pool.of,
          directionFor: _pluginConfigDirection,
        );

      case _SectionKind.builtin:
        return switch (meta.builtin) {
          _SettingsSection.auth => _AuthSectionPanel(
            t: t,
            traktFocusNode: _traktFocusNode,
            debridFocusNode: _debridFocusNode,
            onFocusSidebar: _focusSidebar,
            onFocusRail: _focusScrollRail,
          ),
          _SettingsSection.providers => _ProvidersPanel(t: t),
          _SettingsSection.apiKeys => _ApiKeysPanel(
            t: t,
            focusNodes: _apiKeyFocusNodes,
            onFocusSidebar: _focusSidebar,
            onFocusRail: _focusScrollRail,
          ),
          _SettingsSection.connection => _ConnectionPanel(
            t: t,
            fieldFocusNode: _connectionFieldFocusNode,
            wrapperFocusNode: _connectionWrapperFocusNode,
            testFocusNode: _connectionTestFocusNode,
            saveFocusNode: _connectionSaveFocusNode,
            onFocusSidebar: _focusSidebar,
            onFocusRail: _focusScrollRail,
          ),
          _SettingsSection.subtitles => _SubtitlesPanel(
            t: t,
            focusFor: _pool.of,
            directionFor: _subtitleDirection,
          ),
          _SettingsSection.catalog => _CatalogPanel(
            t: t,
            mediaTab: _catalogMediaTab,
            draft: _catalogDraft,
            onMediaTabChanged: _setCatalogMediaTab,
            onRowChanged: _replaceCatalogRow,
            onAddRow: _addCatalogRow,
            onRemoveRow: _removeCatalogRow,
            onReload: _reloadCatalogFromServer,
            moviesDraft: () => _catalogMovies,
            showsDraft: () => _catalogShows,
            focusFor: _pool.of,
            directionFor: _catalogDirection,
          ),
          _ => _GeneralPanel(t: t),
        };
    }
  }

  bool _scrollRailDirection(TraversalDirection direction) {
    if (direction == TraversalDirection.up) {
      _scrollSettingsBody(-1);
      return true;
    }
    if (direction == TraversalDirection.down) {
      _scrollSettingsBody(1);
      return true;
    }
    if (direction == TraversalDirection.left) {
      return _focusNearestContentToRail();
    }
    if (direction == TraversalDirection.right) return true;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final t = WarpTokens.watch(context, ref);
    final size = MediaQuery.sizeOf(context);
    final scaler = MediaQuery.textScalerOf(context);

    // Plugin pages are discovered at runtime.  While the request is in flight
    // (or if it fails) the builtins render on their own, so Settings never
    // blocks on the network — the page has to work when the backend is the very
    // thing you came here to fix.
    final plugins =
        ref.watch(configurablePluginsProvider).asData?.value ?? const [];
    _sections = _buildSections(plugins);

    // Adopt the saved rows here, before the Catalog panel is built, so it
    // renders the user's actual configuration in the very first frame that has
    // it.  Watched from the page rather than the panel because the page owns
    // the draft — a panel that reaches up to mutate its parent mid-build is
    // always a frame behind, which is what made the panel show built-in
    // defaults until an unrelated rebuild corrected it.
    ref.watch(widgetsConfigProvider).whenData(_syncCatalogFromServer);
    if (!_sections.any((s) => s.id == _sectionId)) {
      // The section we were on no longer exists (plugin uninstalled).  Fall
      // back rather than render an empty panel.
      _sectionId = _sections.first.id;
      afterNextFrame((_) {
        if (mounted) _focusSidebar();
      });
    }
    // Scheduled from build(), where a frame is already in flight, so the bare
    // callback is safe here — but pairing it with the scheduled frame keeps the
    // reap from being deferred indefinitely when the rebuild was the last thing
    // to happen.
    afterNextFrame((_) => _reapFocusNodes());

    final meta = _currentSection;

    final sidebarW = scaler.scale((size.width * 0.175).clamp(240.0, 310.0));
    final hPadSide = scaler.scale((size.width * 0.012).clamp(16.0, 22.0));
    final vPadSide = scaler.scale((size.height * 0.015).clamp(14.0, 22.0));
    final bodyPad = (size.width * 0.0167).clamp(16.0, 28.0);

    return ColoredBox(
      color: const Color(0xFF181818),
      child: Column(
        children: [
          // Offset for the floating tab bar (same pattern as LibraryPage)
          SizedBox(height: t.tabBarHeight),

          Expanded(
            child: Row(
              children: [
                // ── Sidebar ──────────────────────────────────────────────────
                Container(
                  width: sidebarW,
                  decoration: BoxDecoration(
                    border: Border(
                      right: BorderSide(color: Colors.white.withAlpha(18)),
                    ),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xBF000000), Color(0xEB08080E)],
                    ),
                  ),
                  child: Column(
                    children: [
                      // Sidebar header
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: hPadSide,
                          vertical: vPadSide,
                        ),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: Colors.white.withAlpha(18),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: scaler.scale(
                                (size.width * 0.021).clamp(32.0, 40.0),
                              ),
                              height: scaler.scale(
                                (size.width * 0.021).clamp(32.0, 40.0),
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0DB2E2).withAlpha(51),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.settings,
                                color: const Color(0xFF0DB2E2),
                                size: scaler.scale(15),
                              ),
                            ),
                            SizedBox(width: scaler.scale(12)),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'SETTINGS',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: (size.width * 0.0065).clamp(
                                      11.0,
                                      13.0,
                                    ),
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.8,
                                  ),
                                ),
                                Text(
                                  'Warp Media Center',
                                  style: TextStyle(
                                    color: Colors.white.withAlpha(77),
                                    fontSize: (size.width * 0.0055).clamp(
                                      9.0,
                                      11.0,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Nav items
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          children: [
                            for (var i = 0; i < _sections.length; i++)
                              _NavItem(
                                meta: _sections[i],
                                selected: _sectionId == _sections[i].id,
                                onTap: () => _selectSection(_sections[i].id),
                                screenSize: size,
                                focusNode: _sidebarFocusNodes[i],
                                autofocus: i == 0,
                                onDirection: (d) => _sidebarDirection(i, d),
                              ),
                          ],
                        ),
                      ),

                      // Footer version
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: hPadSide,
                          vertical: (size.height * 0.01).clamp(10.0, 14.0),
                        ),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(color: Colors.white.withAlpha(18)),
                          ),
                        ),
                        child: Text(
                          'v1.0.0 · WARP MEDIA CENTER',
                          style: TextStyle(
                            color: Colors.white.withAlpha(51),
                            fontSize: 9,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Content panel ─────────────────────────────────────────────
                Expanded(
                  child: Column(
                    children: [
                      // Content header (icon + label + description)
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: (size.width * 0.0167).clamp(20.0, 32.0),
                          vertical: (size.height * 0.015).clamp(14.0, 20.0),
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(5),
                          border: Border(
                            bottom: BorderSide(
                              color: Colors.white.withAlpha(18),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: (size.width * 0.025).clamp(38.0, 48.0),
                              height: (size.width * 0.025).clamp(38.0, 48.0),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0DB2E2).withAlpha(51),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                meta.icon,
                                color: const Color(0xFF0DB2E2),
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  meta.label,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: (size.width * 0.011).clamp(
                                      15.0,
                                      20.0,
                                    ),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  meta.description,
                                  style: TextStyle(
                                    color: Colors.white.withAlpha(90),
                                    fontSize: (size.width * 0.0065).clamp(
                                      11.0,
                                      13.0,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Scrollable body
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                controller: _contentScrollController,
                                padding: EdgeInsets.all(bodyPad),
                                child: _buildSectionContent(meta, t),
                              ),
                            ),
                            _SettingsScrollRail(
                              focusNode: _scrollRailFocusNode,
                              tokens: t,
                              onDirection: _scrollRailDirection,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _NavItem — Tauri-style: left accent bar + icon box + label/description
// ─────────────────────────────────────────────────────────────────────────────

class _NavItem extends StatefulWidget {
  final _SectionMeta meta;
  final bool selected;
  final VoidCallback onTap;
  final Size screenSize;
  final FocusNode? focusNode;
  final bool autofocus;
  final DpadDirectionCallback? onDirection;

  const _NavItem({
    required this.meta,
    required this.selected,
    required this.onTap,
    required this.screenSize,
    this.focusNode,
    this.autofocus = false,
    this.onDirection,
  });

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final w = widget.screenSize.width;
    final scaler = MediaQuery.textScalerOf(context);
    final selected = widget.selected;
    final meta = widget.meta;
    final iconBoxSize = scaler.scale((w * 0.025).clamp(36.0, 46.0));
    final labelFs = (w * 0.010).clamp(15.0, 17.0);
    final descFs = (w * 0.007).clamp(11.5, 13.0);
    final vPad = scaler.scale(
      (widget.screenSize.height * 0.012).clamp(10.0, 16.0),
    );
    final hPad = scaler.scale((w * 0.012).clamp(14.0, 22.0));

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: DpadFocusable(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        onDirection: widget.onDirection,
        onSelect: widget.onTap,
        autoScroll: false,
        tapToSelect: false,
        builder: (context, state, child) => _buildContent(
          state.focused || _hovered,
          selected,
          meta,
          iconBoxSize,
          labelFs,
          descFs,
          vPad,
          hPad,
        ),
        child: const SizedBox.shrink(),
      ),
    );
  }

  Widget _buildContent(
    bool active,
    bool selected,
    _SectionMeta meta,
    double iconBoxSize,
    double labelFs,
    double descFs,
    double vPad,
    double hPad,
  ) {
    return AnimatedContainer(
      duration: _settingsFocusDuration(context),
      color: !selected && active
          ? Colors.white.withAlpha(18)
          : Colors.transparent,
      child: GestureDetector(
        onTap: widget.onTap,
        child: Stack(
          children: [
            // Row content
            Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
              child: Row(
                children: [
                  // Icon box
                  Container(
                    width: iconBoxSize,
                    height: iconBoxSize,
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFF0DB2E2).withAlpha(64)
                          : (active
                                ? Colors.white.withAlpha(20)
                                : Colors.white.withAlpha(13)),
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: selected
                          ? (_isTvScaled(context)
                                ? null
                                : [
                                    BoxShadow(
                                      color: const Color(
                                        0xFF0DB2E2,
                                      ).withAlpha(56),
                                      blurRadius: 14,
                                    ),
                                  ])
                          : null,
                    ),
                    child: Icon(
                      meta.icon,
                      size: MediaQuery.textScalerOf(context).scale(16),
                      color: selected
                          ? const Color(0xFF0DB2E2)
                          : (active
                                ? Colors.white.withAlpha(160)
                                : Colors.white.withAlpha(102)),
                    ),
                  ),
                  SizedBox(width: MediaQuery.textScalerOf(context).scale(12)),
                  // Label + description
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          meta.label,
                          style: TextStyle(
                            color: selected
                                ? const Color(0xFF0DB2E2)
                                : (active
                                      ? Colors.white.withAlpha(200)
                                      : Colors.white.withAlpha(140)),
                            fontSize: labelFs,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          meta.description,
                          style: TextStyle(
                            color: Colors.white.withAlpha(64),
                            fontSize: descFs,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Left accent bar (active only)
            if (selected)
              Positioned(
                left: 0,
                top: vPad + iconBoxSize * 0.18,
                bottom: vPad + iconBoxSize * 0.18,
                child: Container(
                  width: 3,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0DB2E2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SettingsScrollRail extends StatelessWidget {
  final FocusNode focusNode;
  final WarpTokens tokens;
  final DpadDirectionCallback onDirection;

  const _SettingsScrollRail({
    required this.focusNode,
    required this.tokens,
    required this.onDirection,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 24,
      child: Center(
        child: DpadFocusable(
          focusNode: focusNode,
          onDirection: onDirection,
          onSelect: () {},
          autoScroll: false,
          tapToSelect: false,
          builder: (context, state, child) {
            return AnimatedContainer(
              duration: _settingsFocusDuration(context),
              width: state.focused ? 8 : 4,
              height: 120,
              decoration: BoxDecoration(
                color: state.focused
                    ? const Color(0xFF0DB2E2)
                    : Colors.white.withAlpha(30),
                borderRadius: BorderRadius.circular(999),
                boxShadow: state.focused
                    ? (_isTvScaled(context)
                          ? null
                          : [
                              BoxShadow(
                                color: const Color(0xFF0DB2E2).withAlpha(120),
                                blurRadius: 18,
                                spreadRadius: 2,
                              ),
                            ])
                    : null,
              ),
            );
          },
          child: const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// A view over the four focus nodes belonging to one API-key row.
///
/// Holds no nodes of its own — the pool owns them, so this survives being
/// rebuilt and there is nothing here to dispose.
class _ApiKeyFocus {
  final _FocusPool _pool;
  final String _key;
  bool hasVisibility = true;

  _ApiKeyFocus(this._pool, this._key);

  FocusNode get field => _pool.of('apikey:$_key:field');
  FocusNode get wrapper => _pool.of('apikey:$_key:wrapper');
  FocusNode get visibility => _pool.of('apikey:$_key:visibility');
  FocusNode get save => _pool.of('apikey:$_key:save');
}

// ─────────────────────────────────────────────────────────────────────────────
// Connection Panel — backend URL config + health test
// ─────────────────────────────────────────────────────────────────────────────

class _ConnectionPanel extends ConsumerStatefulWidget {
  final WarpTokens t;
  final FocusNode fieldFocusNode;
  final FocusNode wrapperFocusNode;
  final FocusNode testFocusNode;
  final FocusNode saveFocusNode;
  final bool Function([_SectionMeta? section]) onFocusSidebar;
  final bool Function() onFocusRail;
  const _ConnectionPanel({
    required this.t,
    required this.fieldFocusNode,
    required this.wrapperFocusNode,
    required this.testFocusNode,
    required this.saveFocusNode,
    required this.onFocusSidebar,
    required this.onFocusRail,
  });

  @override
  ConsumerState<_ConnectionPanel> createState() => _ConnectionPanelState();
}

class _ConnectionPanelState extends ConsumerState<_ConnectionPanel> {
  late final TextEditingController _urlCtrl;
  bool _testing = false;
  bool? _testOk;
  String? _testError;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: ref.read(apiBaseUrlProvider));
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  bool _fieldDirection(TraversalDirection direction) {
    if (direction == TraversalDirection.left) return widget.onFocusSidebar();
    if (direction == TraversalDirection.right) return widget.onFocusRail();
    if (direction == TraversalDirection.down) {
      _focusSettingsNode(context, widget.testFocusNode);
      return true;
    }
    if (direction == TraversalDirection.up) return true;
    return false;
  }

  bool _testDirection(TraversalDirection direction) {
    if (direction == TraversalDirection.left) return widget.onFocusSidebar();
    if (direction == TraversalDirection.right) {
      _focusSettingsNode(context, widget.saveFocusNode);
      return true;
    }
    if (direction == TraversalDirection.up) {
      _focusSettingsNode(context, widget.wrapperFocusNode);
      return true;
    }
    if (direction == TraversalDirection.down) return true;
    return false;
  }

  bool _saveDirection(TraversalDirection direction) {
    if (direction == TraversalDirection.left) {
      _focusSettingsNode(context, widget.testFocusNode);
      return true;
    }
    if (direction == TraversalDirection.right) return widget.onFocusRail();
    if (direction == TraversalDirection.up) {
      _focusSettingsNode(context, widget.wrapperFocusNode);
      return true;
    }
    if (direction == TraversalDirection.down) return true;
    return false;
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _testOk = null;
      _testError = null;
    });
    try {
      final testClient = ApiClient(_urlCtrl.text.trim());
      await testClient.get<Map<String, dynamic>>('/api/v1/health');
      if (mounted) {
        setState(() {
          _testing = false;
          _testOk = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _testing = false;
          _testOk = false;
          _testError = e.toString();
        });
      }
    }
  }

  Future<void> _save() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) return;
    ref.read(apiBaseUrlProvider.notifier).update(url);
    await saveBaseUrl(url);
    if (mounted) setState(() => _saved = true);
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _saved = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle('Server Connection', t),
        const SizedBox(height: 8),
        Text(
          'The URL of your Warp MediaCenter backend (default: http://localhost:8000).',
          style: TextStyle(color: Colors.white54, fontSize: t.fontSubtitle),
        ),
        const SizedBox(height: 24),

        // URL field
        WarpDpadTextField(
          controller: _urlCtrl,
          fieldFocusNode: widget.fieldFocusNode,
          wrapperFocusNode: widget.wrapperFocusNode,
          tokens: t,
          onDirection: _fieldDirection,
          moveCursorToEndOnEnter: true,
          enableSelectAllContextMenu: true,
          onSubmitted: (_) => _save(),
          style: TextStyle(color: Colors.white, fontSize: t.fontBody),
          decoration: InputDecoration(
            labelText: 'Backend URL',
            labelStyle: const TextStyle(color: Colors.white38),
            hintText: 'http://localhost:8000',
            hintStyle: const TextStyle(color: Colors.white24),
            filled: true,
            fillColor: Colors.white.withAlpha(8),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.white.withAlpha(30)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.white.withAlpha(30)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFF0DB2E2)),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Buttons
        Row(
          children: [
            _ActionButton(
              label: _testing ? 'Testing…' : 'Test Connection',
              icon: Icons.wifi_tethering,
              onTap: _testing ? null : _testConnection,
              t: t,
              focusNode: widget.testFocusNode,
              onDirection: _testDirection,
            ),
            const SizedBox(width: 12),
            _ActionButton(
              label: _saved ? 'Saved!' : 'Save',
              icon: Icons.save_outlined,
              onTap: _save,
              t: t,
              focusNode: widget.saveFocusNode,
              onDirection: _saveDirection,
            ),
          ],
        ),

        // Test result
        if (_testOk != null) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(
                _testOk! ? Icons.check_circle_outline : Icons.error_outline,
                color: _testOk! ? const Color(0xFF10B981) : Colors.redAccent,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _testOk!
                      ? 'Connection successful!'
                      : 'Connection failed: ${_testError ?? 'Unknown error'}',
                  style: TextStyle(
                    color: _testOk!
                        ? const Color(0xFF10B981)
                        : Colors.redAccent,
                    fontSize: t.fontSubtitle,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// API Keys Panel — masked text fields for all API keys
// ─────────────────────────────────────────────────────────────────────────────

class _ApiKeysPanel extends ConsumerWidget {
  final WarpTokens t;
  final List<_ApiKeyFocus> focusNodes;
  final bool Function([_SectionMeta? section]) onFocusSidebar;
  final bool Function() onFocusRail;
  const _ApiKeysPanel({
    required this.t,
    required this.focusNodes,
    required this.onFocusSidebar,
    required this.onFocusRail,
  });

  bool _focus(BuildContext context, FocusNode node) {
    return _focusSettingsNode(context, node);
  }

  bool _fieldDirection(
    BuildContext context,
    int index,
    bool hasVisibility,
    TraversalDirection direction,
  ) {
    if (direction == TraversalDirection.left) return onFocusSidebar();
    if (direction == TraversalDirection.right) {
      return _focus(
        context,
        hasVisibility ? focusNodes[index].visibility : focusNodes[index].save,
      );
    }
    if (direction == TraversalDirection.up) {
      if (index == 0) return true;
      return _focus(context, focusNodes[index - 1].wrapper);
    }
    if (direction == TraversalDirection.down) {
      if (index >= focusNodes.length - 1) return true;
      return _focus(context, focusNodes[index + 1].wrapper);
    }
    return false;
  }

  bool _visibilityDirection(
    BuildContext context,
    int index,
    TraversalDirection direction,
  ) {
    if (direction == TraversalDirection.left) {
      return _focus(context, focusNodes[index].wrapper);
    }
    if (direction == TraversalDirection.right) {
      return _focus(context, focusNodes[index].save);
    }
    if (direction == TraversalDirection.up) {
      if (index == 0) return true;
      return _focus(context, focusNodes[index - 1].wrapper);
    }
    if (direction == TraversalDirection.down) {
      if (index >= focusNodes.length - 1) return true;
      return _focus(context, focusNodes[index + 1].wrapper);
    }
    return false;
  }

  bool _saveDirection(
    BuildContext context,
    int index,
    bool hasVisibility,
    TraversalDirection direction,
  ) {
    if (direction == TraversalDirection.left) {
      return _focus(
        context,
        hasVisibility
            ? focusNodes[index].visibility
            : focusNodes[index].wrapper,
      );
    }
    if (direction == TraversalDirection.right) return onFocusRail();
    if (direction == TraversalDirection.up) {
      if (index == 0) return true;
      return _focus(context, focusNodes[index - 1].save);
    }
    if (direction == TraversalDirection.down) {
      if (index >= focusNodes.length - 1) return true;
      return _focus(context, focusNodes[index + 1].save);
    }
    return false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle('API Keys', t),
        const SizedBox(height: 8),
        Text(
          'Configure API keys for media providers.',
          style: TextStyle(color: Colors.white54, fontSize: t.fontSubtitle),
        ),
        const SizedBox(height: 24),

        _KeyGroup(
          title: 'TMDB',
          t: t,
          fields: [
            _ApiKeyField(
              label: 'API Key',
              settingKey: _kTmdbApiKey,
              t: t,
              focusNodes: focusNodes[0],
              onFieldDirection: (d) => _fieldDirection(context, 0, true, d),
              onVisibilityDirection: (d) => _visibilityDirection(context, 0, d),
              onSaveDirection: (d) => _saveDirection(context, 0, true, d),
            ),
          ],
        ),
        _KeyGroup(
          title: 'Trakt.tv',
          t: t,
          fields: [
            _ApiKeyField(
              label: 'Client ID',
              settingKey: _kTraktClientId,
              t: t,
              focusNodes: focusNodes[1],
              onFieldDirection: (d) => _fieldDirection(context, 1, true, d),
              onVisibilityDirection: (d) => _visibilityDirection(context, 1, d),
              onSaveDirection: (d) => _saveDirection(context, 1, true, d),
            ),
            _ApiKeyField(
              label: 'Client Secret',
              settingKey: _kTraktClientSecret,
              t: t,
              focusNodes: focusNodes[2],
              onFieldDirection: (d) => _fieldDirection(context, 2, true, d),
              onVisibilityDirection: (d) => _visibilityDirection(context, 2, d),
              onSaveDirection: (d) => _saveDirection(context, 2, true, d),
            ),
          ],
        ),
        _KeyGroup(
          title: 'Real-Debrid',
          t: t,
          fields: [
            _ApiKeyField(
              label: 'Client ID',
              settingKey: _kDebridClientId,
              t: t,
              focusNodes: focusNodes[3],
              onFieldDirection: (d) => _fieldDirection(context, 3, true, d),
              onVisibilityDirection: (d) => _visibilityDirection(context, 3, d),
              onSaveDirection: (d) => _saveDirection(context, 3, true, d),
            ),
            _ApiKeyField(
              label: 'Client Secret',
              settingKey: _kDebridClientSecret,
              t: t,
              focusNodes: focusNodes[4],
              onFieldDirection: (d) => _fieldDirection(context, 4, true, d),
              onVisibilityDirection: (d) => _visibilityDirection(context, 4, d),
              onSaveDirection: (d) => _saveDirection(context, 4, true, d),
            ),
          ],
        ),
        _KeyGroup(
          title: 'Torrent API',
          t: t,
          fields: [
            _ApiKeyField(
              label: 'API URL',
              settingKey: _kTorrentApiUrl,
              t: t,
              focusNodes: focusNodes[5],
              obscure: false,
              onFieldDirection: (d) => _fieldDirection(context, 5, false, d),
              onSaveDirection: (d) => _saveDirection(context, 5, false, d),
            ),
            _ApiKeyField(
              label: 'API Key',
              settingKey: _kTorrentApiKey,
              t: t,
              focusNodes: focusNodes[6],
              onFieldDirection: (d) => _fieldDirection(context, 6, true, d),
              onVisibilityDirection: (d) => _visibilityDirection(context, 6, d),
              onSaveDirection: (d) => _saveDirection(context, 6, true, d),
            ),
          ],
        ),
      ],
    );
  }
}

class _KeyGroup extends StatelessWidget {
  final String title;
  final List<Widget> fields;
  final WarpTokens t;

  const _KeyGroup({required this.title, required this.fields, required this.t});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: Colors.white60,
              fontSize: t.fontSubtitle,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 10),
          ...fields,
        ],
      ),
    );
  }
}

class _ApiKeyField extends ConsumerStatefulWidget {
  final String label;
  final String settingKey;
  final bool obscure;
  final WarpTokens t;
  final _ApiKeyFocus focusNodes;
  final DpadDirectionCallback onFieldDirection;
  final DpadDirectionCallback? onVisibilityDirection;
  final DpadDirectionCallback onSaveDirection;

  const _ApiKeyField({
    required this.label,
    required this.settingKey,
    required this.t,
    required this.focusNodes,
    required this.onFieldDirection,
    required this.onSaveDirection,
    this.obscure = true,
    this.onVisibilityDirection,
  });

  @override
  ConsumerState<_ApiKeyField> createState() => _ApiKeyFieldState();
}

class _ApiKeyFieldState extends ConsumerState<_ApiKeyField> {
  late final TextEditingController _ctrl;
  bool _showText = false;
  bool _saving = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final val = _ctrl.text.trim();
    if (val.isEmpty) return;
    setState(() => _saving = true);
    try {
      final client = ref.read(apiClientProvider);
      await client.put<Map<String, dynamic>>(
        '/api/v1/settings/${widget.settingKey}',
        body: {'value': val},
      );
      if (mounted) {
        setState(() {
          _saving = false;
          _saved = true;
        });
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) setState(() => _saved = false);
      }
    } catch (_) {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    widget.focusNodes.hasVisibility = widget.obscure;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: WarpDpadTextField(
              controller: _ctrl,
              fieldFocusNode: widget.focusNodes.field,
              wrapperFocusNode: widget.focusNodes.wrapper,
              tokens: t,
              onDirection: widget.onFieldDirection,
              obscureText: widget.obscure && !_showText,
              style: TextStyle(
                color: Colors.white,
                fontSize: t.fontSubtitle,
                fontFamily: 'monospace',
              ),
              decoration: InputDecoration(
                labelText: widget.label,
                labelStyle: const TextStyle(
                  color: Colors.white38,
                  fontSize: 12,
                ),
                filled: true,
                fillColor: Colors.white.withAlpha(8),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.white.withAlpha(25)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.white.withAlpha(25)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFF0DB2E2)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (widget.obscure) ...[
            WarpDpadButton(
              tokens: t,
              focusNode: widget.focusNodes.visibility,
              onDirection: widget.onVisibilityDirection,
              onSelect: () => setState(() => _showText = !_showText),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              backgroundColor: Colors.white.withAlpha(8),
              borderColor: Colors.white.withAlpha(20),
              borderRadius: 8,
              child: Icon(
                _showText ? Icons.visibility_off : Icons.visibility,
                color: Colors.white54,
                size: 16,
              ),
            ),
            const SizedBox(width: 8),
          ],
          WarpDpadButton(
            tokens: t,
            focusNode: widget.focusNodes.save,
            onDirection: widget.onSaveDirection,
            enabled: !_saving,
            onSelect: _save,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            backgroundColor: _saved
                ? const Color(0xFF10B981).withAlpha(30)
                : const Color(0xFF0DB2E2).withAlpha(20),
            borderColor: _saved
                ? const Color(0xFF10B981).withAlpha(80)
                : const Color(0xFF0DB2E2).withAlpha(60),
            borderRadius: 8,
            child: _saving
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.5,
                      color: Color(0xFF0DB2E2),
                    ),
                  )
                : Icon(
                    _saved ? Icons.check : Icons.save_outlined,
                    color: _saved
                        ? const Color(0xFF10B981)
                        : const Color(0xFF0DB2E2),
                    size: 16,
                  ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Providers Panel — shows status of TMDB, Trakt, RealDebrid, TorrentAPI
// ─────────────────────────────────────────────────────────────────────────────

class _ProvidersPanel extends ConsumerWidget {
  final WarpTokens t;
  const _ProvidersPanel({required this.t});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(providersStatusProvider);
    return async.when(
      loading: () => const Center(
        child: CircularProgressIndicator(
          color: Color(0xFF0DB2E2),
          strokeWidth: 2,
        ),
      ),
      error: (e, _) => Text(
        '$e',
        style: TextStyle(color: Colors.redAccent, fontSize: t.fontBody),
      ),
      data: (resp) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle('Provider Status', t),
          const SizedBox(height: 16),
          _ProviderRow(name: 'TMDB', status: resp.tmdb, t: t),
          _ProviderRow(name: 'Trakt.tv', status: resp.trakt, t: t),
          _ProviderRow(name: 'Real-Debrid', status: resp.realdebrid, t: t),
          _ProviderRow(name: 'Torrent API', status: resp.torrentApi, t: t),
        ],
      ),
    );
  }
}

class _ProviderRow extends StatelessWidget {
  final String name;
  final ProviderStatus status;
  final WarpTokens t;

  const _ProviderRow({
    required this.name,
    required this.status,
    required this.t,
  });

  @override
  Widget build(BuildContext context) {
    final ok =
        status.authenticated == true ||
        status.status == 'configured' ||
        status.status == 'available';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(8),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withAlpha(15)),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: ok ? const Color(0xFF10B981) : Colors.white30,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              name,
              style: TextStyle(color: Colors.white, fontSize: t.fontBody),
            ),
          ),
          Text(
            status.status,
            style: TextStyle(color: Colors.white38, fontSize: t.fontSubtitle),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Trakt Panel — device flow auth
// ─────────────────────────────────────────────────────────────────────────────

class _TraktPanel extends ConsumerStatefulWidget {
  final WarpTokens t;
  final FocusNode focusNode;
  final DpadDirectionCallback onDirection;
  const _TraktPanel({
    required this.t,
    required this.focusNode,
    required this.onDirection,
  });

  @override
  ConsumerState<_TraktPanel> createState() => _TraktPanelState();
}

class _TraktPanelState extends ConsumerState<_TraktPanel> {
  bool _starting = false;
  TraktAuthStartResponse? _deviceFlow;
  Timer? _pollTimer;
  String? _error;
  bool _authed = false;

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _startFlow() async {
    setState(() {
      _starting = true;
      _error = null;
      _deviceFlow = null;
    });
    try {
      final client = ref.read(apiClientProvider);
      final raw = await client.post<Map<String, dynamic>>(
        '/api/v1/trakt/auth/start',
        body: {},
      );
      final resp = TraktAuthStartResponse.fromJson(raw);
      setState(() {
        _deviceFlow = resp;
        _starting = false;
      });
      _pollTimer = Timer.periodic(
        Duration(seconds: resp.interval),
        (_) => _pollStatus(),
      );
    } catch (e) {
      setState(() {
        _error = e.toString();
        _starting = false;
      });
    }
  }

  Future<void> _pollStatus() async {
    try {
      final client = ref.read(apiClientProvider);
      final raw = await client.get<Map<String, dynamic>>(
        '/api/v1/trakt/auth/status',
      );
      final status = AuthStatus.fromJson(raw);
      if (status.authenticated) {
        _pollTimer?.cancel();
        setState(() {
          _authed = true;
          _deviceFlow = null;
        });
        ref.invalidate(traktAuthStatusProvider);
      }
    } catch (_) {}
  }

  Future<void> _disconnect() async {
    try {
      final client = ref.read(apiClientProvider);
      await client.post<void>('/api/v1/trakt/auth/clear', body: {});
      ref.invalidate(traktAuthStatusProvider);
      ref.invalidate(traktAccountProvider);
      setState(() => _authed = false);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final authAsync = ref.watch(traktAuthStatusProvider);
    final accountAsync = ref.watch(traktAccountProvider);

    return authAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(
          color: Color(0xFF0DB2E2),
          strokeWidth: 2,
        ),
      ),
      error: (e, _) => Text(
        '$e',
        style: TextStyle(color: Colors.redAccent, fontSize: t.fontBody),
      ),
      data: (status) {
        final isAuthed = _authed || status.authenticated;

        String? detail;
        if (isAuthed) {
          final profile = accountAsync.asData?.value;
          if (profile != null) {
            final vipTag = profile.vip ? ' · VIP' : '';
            detail = '@${profile.username}$vipTag';
          } else if (status.expiresAt != null) {
            detail = 'Token expires ${status.expiresAt}';
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionTitle('Trakt.tv', t),
            const SizedBox(height: 8),
            Text(
              'Connect your Trakt account to sync watch history and ratings.',
              style: TextStyle(color: Colors.white54, fontSize: t.fontSubtitle),
            ),
            const SizedBox(height: 24),
            if (isAuthed)
              _ConnectedBox(
                provider: 'Trakt.tv',
                detail: detail,
                onDisconnect: _disconnect,
                t: t,
                focusNode: widget.focusNode,
                onDirection: widget.onDirection,
              )
            else if (_deviceFlow != null)
              _DeviceFlowBox(flow: _deviceFlow!, t: t)
            else ...[
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontSize: 13,
                    ),
                  ),
                ),
              _ActionButton(
                label: _starting ? 'Connecting…' : 'Connect Trakt',
                icon: Icons.favorite_border,
                onTap: _starting ? null : _startFlow,
                t: t,
                focusNode: widget.focusNode,
                onDirection: widget.onDirection,
              ),
            ],
          ],
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// RealDebrid Panel — device flow (start → complete)
// ─────────────────────────────────────────────────────────────────────────────

class _DebridPanel extends ConsumerStatefulWidget {
  final WarpTokens t;
  final FocusNode focusNode;
  final DpadDirectionCallback onDirection;
  const _DebridPanel({
    required this.t,
    required this.focusNode,
    required this.onDirection,
  });

  @override
  ConsumerState<_DebridPanel> createState() => _DebridPanelState();
}

class _DebridPanelState extends ConsumerState<_DebridPanel> {
  bool _starting = false;
  Map<String, dynamic>? _flowData; // raw start response
  Timer? _pollTimer;
  String? _error;
  bool _authed = false;

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _startFlow() async {
    setState(() {
      _starting = true;
      _error = null;
      _flowData = null;
    });
    try {
      final client = ref.read(apiClientProvider);
      final raw = await client.post<Map<String, dynamic>>(
        '/api/v1/debrid/auth/start',
        body: {},
      );
      setState(() {
        _flowData = raw;
        _starting = false;
      });
      // Poll completion
      final interval = (raw['interval'] as num?)?.toInt() ?? 5;
      _pollTimer = Timer.periodic(
        Duration(seconds: interval),
        (_) => _pollStatus(),
      );
    } catch (e) {
      setState(() {
        _error = e.toString();
        _starting = false;
      });
    }
  }

  Future<void> _pollStatus() async {
    try {
      final client = ref.read(apiClientProvider);
      final raw = await client.get<Map<String, dynamic>>(
        '/api/v1/debrid/auth/status',
      );
      final status = AuthStatus.fromJson(raw);
      if (status.authenticated) {
        _pollTimer?.cancel();
        setState(() {
          _authed = true;
          _flowData = null;
        });
        ref.invalidate(debridAuthStatusProvider);
        ref.invalidate(debridAccountProvider);
      }
    } catch (_) {}
  }

  Future<void> _disconnect() async {
    try {
      final client = ref.read(apiClientProvider);
      await client.post<void>('/api/v1/debrid/auth/clear', body: {});
      ref.invalidate(debridAuthStatusProvider);
      ref.invalidate(debridAccountProvider);
      setState(() {
        _authed = false;
        _flowData = null;
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final authAsync = ref.watch(debridAuthStatusProvider);
    final accountAsync = ref.watch(debridAccountProvider);

    return authAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(
          color: Color(0xFF0DB2E2),
          strokeWidth: 2,
        ),
      ),
      error: (e, _) => Text(
        '$e',
        style: TextStyle(color: Colors.redAccent, fontSize: t.fontBody),
      ),
      data: (status) {
        final isAuthed = _authed || status.authenticated;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionTitle('Real-Debrid', t),
            const SizedBox(height: 8),
            Text(
              'Link your Real-Debrid account to unlock cached torrent streaming.',
              style: TextStyle(color: Colors.white54, fontSize: t.fontSubtitle),
            ),
            const SizedBox(height: 24),
            if (isAuthed) ...[
              _ConnectedBox(
                provider: 'Real-Debrid',
                detail: accountAsync.asData?.value != null
                    ? '${accountAsync.asData!.value!.username} • Premium until ${accountAsync.asData!.value!.expiration}'
                    : null,
                onDisconnect: _disconnect,
                t: t,
                focusNode: widget.focusNode,
                onDirection: widget.onDirection,
              ),
            ] else if (_flowData != null)
              _DebridFlowBox(data: _flowData!, t: t)
            else ...[
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontSize: 13,
                    ),
                  ),
                ),
              _ActionButton(
                label: _starting ? 'Connecting…' : 'Connect Real-Debrid',
                icon: Icons.download_outlined,
                onTap: _starting ? null : _startFlow,
                t: t,
                focusNode: widget.focusNode,
                onDirection: widget.onDirection,
              ),
            ],
          ],
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Auth Section Panel — combines Trakt + Debrid (mirrors Tauri's auth section)
// ─────────────────────────────────────────────────────────────────────────────

class _AuthSectionPanel extends StatelessWidget {
  final WarpTokens t;
  final FocusNode traktFocusNode;
  final FocusNode debridFocusNode;
  final bool Function([_SectionMeta? section]) onFocusSidebar;
  final bool Function() onFocusRail;
  const _AuthSectionPanel({
    required this.t,
    required this.traktFocusNode,
    required this.debridFocusNode,
    required this.onFocusSidebar,
    required this.onFocusRail,
  });

  bool _traktDirection(BuildContext context, TraversalDirection direction) {
    if (direction == TraversalDirection.left) return onFocusSidebar();
    if (direction == TraversalDirection.right) return onFocusRail();
    if (direction == TraversalDirection.down) {
      _focusSettingsNode(context, debridFocusNode);
      return true;
    }
    if (direction == TraversalDirection.up) return true;
    return false;
  }

  bool _debridDirection(BuildContext context, TraversalDirection direction) {
    if (direction == TraversalDirection.left) return onFocusSidebar();
    if (direction == TraversalDirection.right) return onFocusRail();
    if (direction == TraversalDirection.up) {
      _focusSettingsNode(context, traktFocusNode);
      return true;
    }
    if (direction == TraversalDirection.down) return true;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TraktPanel(
          t: t,
          focusNode: traktFocusNode,
          onDirection: (d) => _traktDirection(context, d),
        ),
        const SizedBox(height: 24),
        Divider(color: Colors.white.withAlpha(18), height: 1),
        const SizedBox(height: 24),
        _DebridPanel(
          t: t,
          focusNode: debridFocusNode,
          onDirection: (d) => _debridDirection(context, d),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Catalog Panel — 6-slot widget configuration, mirrors CatalogConfigPanel.tsx
// ─────────────────────────────────────────────────────────────────────────────

/// Configures which lists the Movies and Shows home tabs show.
///
/// Rows are variable-length (see `kMinWidgets`/`kMaxWidgets`), and the draft
/// they render lives on `_SettingsPageState` rather than here — the page owns
/// the focus keys, and a second copy of the row count would be a source of
/// drift. This widget is presentational plus the save/refresh calls.
class _CatalogPanel extends ConsumerStatefulWidget {
  final WarpTokens t;
  final String mediaTab;
  final List<WidgetConfig> draft;
  final ValueChanged<String> onMediaTabChanged;
  final void Function(int index, WidgetConfig config) onRowChanged;
  final VoidCallback onAddRow;
  final ValueChanged<int> onRemoveRow;

  /// Ask the page to re-adopt the server's rows (Refresh Widgets).
  final VoidCallback onReload;
  final List<WidgetConfig> Function() moviesDraft;
  final List<WidgetConfig> Function() showsDraft;
  final FocusNode Function(String key) focusFor;
  final DpadDirectionCallback? Function(String key) directionFor;

  const _CatalogPanel({
    required this.t,
    required this.mediaTab,
    required this.draft,
    required this.onMediaTabChanged,
    required this.onRowChanged,
    required this.onAddRow,
    required this.onRemoveRow,
    required this.onReload,
    required this.moviesDraft,
    required this.showsDraft,
    required this.focusFor,
    required this.directionFor,
  });

  @override
  ConsumerState<_CatalogPanel> createState() => _CatalogPanelState();
}

class _CatalogPanelState extends ConsumerState<_CatalogPanel> {
  bool _saving = false;
  bool _savedOk = false;
  String? _saveError;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _savedOk = false;
      _saveError = null;
    });
    try {
      await saveWidgets(
        ref.read(apiClientProvider),
        widget.moviesDraft(),
        widget.showsDraft(),
      );
      if (!mounted) return;
      // Without this the Movies and Shows tabs keep serving the previously
      // fetched config until something else happens to invalidate it, so a save
      // looked like it had silently done nothing.
      ref.invalidate(widgetsConfigProvider);
      setState(() {
        _saving = false;
        _savedOk = true;
      });
      await Future.delayed(const Duration(milliseconds: 2500));
      if (mounted) setState(() => _savedOk = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = _readableError(e);
        });
      }
    }
  }

  /// Surface the backend's validation message rather than a raw Dio dump.
  ///
  /// Saving is where bad input is now rejected — too many rows, a missing
  /// source — and the reason is in the response body.
  String _readableError(Object error) {
    final text = error.toString();
    final match = RegExp(r'"detail"\s*:\s*"([^"]+)"').firstMatch(text);
    return match?.group(1) ?? text;
  }

  void _refresh() {
    ref.invalidate(widgetsConfigProvider);
    ref.invalidate(catalogDataProvider);
    // Sources may have changed since the picker was last opened — a plugin
    // enabled from the Plugins page publishes new lists.
    ref.invalidate(catalogDefinitionsProvider);
    // Drop the local draft too, so the refetched rows are adopted rather than
    // sitting behind an already-initialised draft.
    widget.onReload();
  }

  void _openConfigure(int idx) {
    final draft = widget.draft;
    if (idx < kPinnedRowCount || idx >= draft.length) return;
    showDialog<WidgetConfig>(
      context: context,
      barrierColor: Colors.black.withAlpha(160),
      builder: (_) => _ConfigureWidgetDialog(
        widgetIndex: idx,
        mediaType: widget.mediaTab,
        current: draft[idx],
        t: widget.t,
      ),
    ).then((selected) {
      // afterNextFrame, not addPostFrameCallback: dismissing a dialog with the
      // remote dirties nothing, so a bare post-frame callback can simply never
      // run and focus would be left nowhere.
      afterNextFrame((_) {
        if (!mounted) return;
        _focusSettingsNode(context, widget.focusFor('catalog:configure:$idx'));
      });
      if (selected == null) return;
      widget.onRowChanged(idx, selected);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    // Watched only for its loading state — the page adopts the data itself,
    // before this panel is built.
    final configAsync = ref.watch(widgetsConfigProvider);

    final rows = widget.draft;
    final canAdd = rows.length < kMaxWidgets;
    final canRemove = rows.length > kPinnedRowCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Card container — "CATALOG CONFIGURATION"
        Container(
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(5),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withAlpha(15)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Card header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
                child: Row(
                  children: [
                    const Icon(
                      Icons.grid_view_outlined,
                      color: Color(0xFF0DB2E2),
                      size: 16,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'CATALOG CONFIGURATION',
                      style: TextStyle(
                        color: Colors.white.withAlpha(140),
                        fontSize: t.fontSubtitle,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${rows.length} / $kMaxWidgets rows',
                      style: TextStyle(
                        color: Colors.white.withAlpha(90),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),

              Divider(color: Colors.white.withAlpha(13), height: 1),

              // Movies / Shows toggle — centered
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: Center(
                  child: _MediaToggle(
                    selected: widget.mediaTab,
                    onChanged: widget.onMediaTabChanged,
                    t: t,
                    movieFocusNode: widget.focusFor('catalog:movies'),
                    showFocusNode: widget.focusFor('catalog:shows'),
                    movieDirection: widget.directionFor('catalog:movies'),
                    showDirection: widget.directionFor('catalog:shows'),
                  ),
                ),
              ),

              // Loading / error state
              if (configAsync.isLoading && rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF0DB2E2),
                      strokeWidth: 2,
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  itemCount: rows.length,
                  separatorBuilder: (context, i) => const SizedBox(height: 6),
                  itemBuilder: (_, idx) {
                    // Row 0 is fixed: rendered dimmed, with no controls at all.
                    if (idx < kPinnedRowCount) {
                      return _WidgetRow(
                        index: idx,
                        config: rows[idx],
                        onConfigure: null,
                        t: t,
                        pinned: true,
                      );
                    }
                    return _WidgetRow(
                      index: idx,
                      config: rows[idx],
                      onConfigure: () => _openConfigure(idx),
                      onRemove: canRemove
                          ? () => widget.onRemoveRow(idx)
                          : null,
                      t: t,
                      focusNode: widget.focusFor('catalog:configure:$idx'),
                      onDirection: widget.directionFor(
                        'catalog:configure:$idx',
                      ),
                      removeFocusNode: canRemove
                          ? widget.focusFor('catalog:remove:$idx')
                          : null,
                      onRemoveDirection: canRemove
                          ? widget.directionFor('catalog:remove:$idx')
                          : null,
                    );
                  },
                ),

              // Add row
              if (canAdd)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: _ActionButton(
                    label: 'Add Row',
                    icon: Icons.add,
                    onTap: widget.onAddRow,
                    t: t,
                    accent: false,
                    focusNode: widget.focusFor('catalog:addRow'),
                    onDirection: widget.directionFor('catalog:addRow'),
                  ),
                ),

              Divider(color: Colors.white.withAlpha(13), height: 1),

              // Action buttons: Save + Refresh Widgets
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Row(
                  children: [
                    _ActionButton(
                      label: _saving
                          ? 'Saving…'
                          : (_savedOk ? 'Saved!' : 'Save'),
                      icon: _savedOk ? Icons.check : Icons.save_outlined,
                      onTap: _saving ? null : _save,
                      t: t,
                      accent: true,
                      focusNode: widget.focusFor('catalog:save'),
                      onDirection: widget.directionFor('catalog:save'),
                    ),
                    const SizedBox(width: 10),
                    _ActionButton(
                      label: 'Refresh Widgets',
                      icon: Icons.refresh_outlined,
                      onTap: _refresh,
                      t: t,
                      accent: false,
                      focusNode: widget.focusFor('catalog:refresh'),
                      onDirection: widget.directionFor('catalog:refresh'),
                    ),
                  ],
                ),
              ),

              // Save error
              if (_saveError != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text(
                    _saveError!,
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Movies / Shows pill toggle ────────────────────────────────────────────────

class _MediaToggle extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onChanged;
  final WarpTokens t;
  final FocusNode movieFocusNode;
  final FocusNode showFocusNode;
  final DpadDirectionCallback? movieDirection;
  final DpadDirectionCallback? showDirection;
  const _MediaToggle({
    required this.selected,
    required this.onChanged,
    required this.t,
    required this.movieFocusNode,
    required this.showFocusNode,
    required this.movieDirection,
    required this.showDirection,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(10),
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: ['movies', 'shows'].map((tab) {
          final isActive = selected == tab;
          return WarpDpadButton(
            tokens: t,
            focusNode: tab == 'movies' ? movieFocusNode : showFocusNode,
            onDirection: tab == 'movies' ? movieDirection : showDirection,
            onSelect: () => onChanged(tab),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            backgroundColor: isActive
                ? const Color(0xFF0DB2E2)
                : Colors.transparent,
            focusBackgroundColor: isActive
                ? const Color(0xFF0DB2E2)
                : Colors.white.withAlpha(20),
            borderColor: Colors.transparent,
            // The focus ring must contrast with the fill it sits on, and the
            // selected tab's fill *is* the accent colour. Left to default, the
            // ring is drawn accent-on-accent and is invisible — so arriving
            // from the sidebar onto the already-selected tab looked like focus
            // had gone nowhere, and the ring only "appeared" once you arrowed
            // onto the unselected tab, which has a transparent fill.
            focusBorderColor: isActive ? Colors.white : const Color(0xFF7FE0FA),
            borderRadius: 8,
            child: Text(
              tab[0].toUpperCase() + tab.substring(1),
              style: TextStyle(
                color: isActive ? Colors.white : Colors.white.withAlpha(100),
                fontSize: t.fontBody,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ── Single widget row ─────────────────────────────────────────────────────────

class _WidgetRow extends StatelessWidget {
  final int index;
  final WidgetConfig config;

  /// Null on the pinned row, which has no Configure control.
  final VoidCallback? onConfigure;
  final WarpTokens t;
  final bool pinned;
  final FocusNode? focusNode;
  final DpadDirectionCallback? onDirection;

  /// Null when nothing below the pinned row would be left to remove.
  final VoidCallback? onRemove;
  final FocusNode? removeFocusNode;
  final DpadDirectionCallback? onRemoveDirection;

  const _WidgetRow({
    required this.index,
    required this.config,
    required this.onConfigure,
    required this.t,
    this.pinned = false,
    this.focusNode,
    this.onDirection,
    this.onRemove,
    this.removeFocusNode,
    this.onRemoveDirection,
  });

  @override
  Widget build(BuildContext context) {
    // The source id, not a hardcoded TMDb/Trakt pair — with plugins installed a
    // row can come from anywhere, and the id is the only label we can be sure of
    // without another round trip.
    final sourceLabel = _prettySource(config.sourceId);
    final categoryLabel = config.category.replaceAll('_', ' ');
    // Local so Dart can promote it — a nullable field never promotes.
    final remove = onRemove;
    final configure = onConfigure;

    // The pinned row is shown at reduced contrast so it reads as present but
    // not actionable, rather than as a control that has stopped working.
    final titleColor = pinned ? Colors.white.withAlpha(110) : Colors.white;
    final subColor = Colors.white.withAlpha(pinned ? 70 : 100);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withAlpha(12)),
      ),
      child: Row(
        children: [
          // Number badge
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: const Color(0xFF0DB2E2).withAlpha(pinned ? 14 : 30),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text(
                '${index + 1}',
                style: TextStyle(
                  color: const Color(0xFF0DB2E2).withAlpha(pinned ? 130 : 255),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),

          // Title + source label
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  config.title,
                  style: TextStyle(
                    color: titleColor,
                    fontSize: t.fontBody,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  pinned
                      ? 'Always first · not configurable'
                      : '$sourceLabel · $categoryLabel',
                  style: TextStyle(color: subColor, fontSize: t.fontSubtitle),
                ),
              ],
            ),
          ),

          // Configure button — or a static "Fixed" chip when pinned.
          if (configure == null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(5),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white.withAlpha(12)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline,
                    color: Colors.white.withAlpha(70),
                    size: 13,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Fixed',
                    style: TextStyle(
                      color: Colors.white.withAlpha(70),
                      fontSize: t.fontSubtitle,
                    ),
                  ),
                ],
              ),
            )
          else
            WarpDpadButton(
              tokens: t,
              focusNode: focusNode,
              onDirection: onDirection,
              onSelect: configure,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              backgroundColor: Colors.white.withAlpha(8),
              borderColor: Colors.white.withAlpha(20),
              borderRadius: 8,
              child: Row(
                children: [
                  Icon(
                    Icons.tune,
                    color: Colors.white.withAlpha(160),
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Configure',
                    style: TextStyle(
                      color: Colors.white.withAlpha(160),
                      fontSize: t.fontSubtitle,
                    ),
                  ),
                ],
              ),
            ),

          if (remove != null) ...[
            const SizedBox(width: 8),
            WarpDpadButton(
              tokens: t,
              focusNode: removeFocusNode,
              onDirection: onRemoveDirection,
              onSelect: remove,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              backgroundColor: Colors.white.withAlpha(8),
              borderColor: Colors.white.withAlpha(20),
              focusBackgroundColor: const Color(0x33F87171),
              focusBorderColor: const Color(0xFFF87171),
              borderRadius: 8,
              child: Icon(
                Icons.remove_circle_outline,
                color: Colors.white.withAlpha(160),
                size: 14,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Human-readable name for a catalog source id.
///
/// Only the built-ins get a nicer name; a plugin's id is already close enough to
/// its display name, and looking the real label up would mean this row waiting
/// on the definitions request just to draw a subtitle.
String _prettySource(String id) => switch (id) {
  'tmdb' => 'TMDb',
  'trakt' => 'Trakt',
  'warp' => 'My Library',
  'local' => 'Local',
  _ => id,
};

// ─────────────────────────────────────────────────────────────────────────────
// Configure Widget Dialog
// ─────────────────────────────────────────────────────────────────────────────

class _CatalogDialogPosition {
  final int globalIndex;
  final int groupIndex;
  final int indexInGroup;
  final int row;
  final int column;

  const _CatalogDialogPosition({
    required this.globalIndex,
    required this.groupIndex,
    required this.indexInGroup,
    required this.row,
    required this.column,
  });
}

/// Picks the list one home row shows.
///
/// The source tabs across the top and every card below them come from
/// `catalogDefinitionsProvider` — the server-side registry that built-in TMDb,
/// the legacy Trakt integration and every enabled catalog plugin all contribute
/// to. Nothing about a source is compiled in here, which is the whole point:
/// installing a catalog plugin adds a tab and its lists with no client change.
/// Catalog sources the picker does not offer.
///
/// `warp` publishes Continue Watching, which is now pinned as row 1 and cannot
/// be chosen, so a tab holding it would be a tab of things you cannot pick.
/// The source itself stays registered — the pinned row still fetches from it —
/// it is only hidden from this menu.
const _kHiddenPickerSources = {'warp'};

class _ConfigureWidgetDialog extends ConsumerStatefulWidget {
  final int widgetIndex;
  final String mediaType; // 'movies' | 'shows'
  final WidgetConfig current;
  final WarpTokens t;

  const _ConfigureWidgetDialog({
    required this.widgetIndex,
    required this.mediaType,
    required this.current,
    required this.t,
  });

  @override
  ConsumerState<_ConfigureWidgetDialog> createState() =>
      _ConfigureWidgetDialogState();
}

class _ConfigureWidgetDialogState extends ConsumerState<_ConfigureWidgetDialog>
    with WidgetsBindingObserver, ModalFocusRestore<_ConfigureWidgetDialog> {
  /// Currently selected source id, or null until the definitions arrive and we
  /// can tell whether the row's own source still exists.
  String? _sourceId;

  final _closeFocusNode = FocusNode(debugLabel: 'SettingsCatalogDialogClose');
  final _dialogScrollController = ScrollController();
  final _dialogScrollRailFocusNode = FocusNode(
    debugLabel: 'SettingsCatalogDialogScrollRail',
  );

  /// One per source tab. Variable-length now that sources are installable, so
  /// it is synced from the definitions on every build, exactly as the card
  /// nodes are.
  final List<FocusNode> _sourceFocusNodes = [];
  final List<FocusNode> _cardFocusNodes = [];

  /// The media type the definitions are filtered by. The dialog's `mediaType`
  /// is the settings-panel tab name ('movies'/'shows'); list definitions use the
  /// singular wire values.
  String get _wireMediaType => widget.mediaType == 'movies' ? 'movie' : 'show';

  @override
  void dispose() {
    _closeFocusNode.dispose();
    _dialogScrollController.dispose();
    _dialogScrollRailFocusNode.dispose();
    for (final node in _sourceFocusNodes) {
      node.dispose();
    }
    for (final node in _cardFocusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _syncNodes(List<FocusNode> nodes, int length, String label) {
    while (nodes.length > length) {
      nodes.removeLast().dispose();
    }
    while (nodes.length < length) {
      nodes.add(FocusNode(debugLabel: '$label-${nodes.length}'));
    }
  }

  /// Sources that publish at least one list for this media type.
  ///
  /// A source with nothing to offer here is hidden rather than shown empty —
  /// TheTVDB's movie-only sorts should not put a dead "TheTVDB" tab on the Shows
  /// picker.
  List<CatalogSourceDef> _sourcesFor(CatalogDefinitions defs) {
    final wire = _wireMediaType;
    return [
      for (final source in defs.sources)
        if (!_kHiddenPickerSources.contains(source.id) &&
            source.lists.any((l) => l.mediaTypes.contains(wire)))
          source,
    ];
  }

  /// The source whose tab is active, resolved against what actually exists.
  ///
  /// The row's saved source may have been uninstalled since, so this falls back
  /// to the first available rather than leaving the dialog blank.
  String _activeSource(List<CatalogSourceDef> sources) {
    if (sources.isEmpty) return '';
    final preferred = _sourceId ?? widget.current.sourceId;
    if (sources.any((s) => s.id == preferred)) return preferred;
    return sources.first.id;
  }

  List<CatalogListDef> _listsFor(
    List<CatalogSourceDef> sources,
    String sourceId,
  ) {
    final wire = _wireMediaType;
    final source = sources.firstWhere(
      (s) => s.id == sourceId,
      orElse: () => const CatalogSourceDef(id: '', label: ''),
    );
    return [
      for (final list in source.lists)
        if (list.mediaTypes.contains(wire)) list,
    ];
  }

  /// Lists bucketed by group, in the order the group headers render.
  ///
  /// A group this build has never heard of sorts last but is still shown — a
  /// newer plugin inventing a group must not have its lists silently dropped.
  Map<String, List<CatalogListDef>> _grouped(List<CatalogListDef> lists) {
    final result = <String, List<CatalogListDef>>{};
    for (final def in lists) {
      result.putIfAbsent(def.group, () => []).add(def);
    }
    final ordered = result.keys.toList()
      ..sort((a, b) {
        final rank = catalogGroupRank(a).compareTo(catalogGroupRank(b));
        return rank != 0 ? rank : a.compareTo(b);
      });
    return {for (final key in ordered) key: result[key]!};
  }

  void _select(CatalogListDef def, String sourceId) {
    if (def.directory) {
      _openDirectory(def, sourceId);
      return;
    }
    Navigator.of(context).pop(
      WidgetConfig(
        source: sourceId,
        // `provider` is kept equal to `source` so a config written by this build
        // still resolves on a backend that only knows the older field.
        provider: sourceId,
        category: def.id,
        title: def.title,
        params: (def.params?.isEmpty ?? true) ? null : def.params,
      ),
    );
  }

  /// Browse a directory in a second modal, then assign whatever the user picks.
  ///
  /// This dialog stays mounted underneath. The focused card is captured *before*
  /// opening so it can be restored on cancel — dismissing a modal with a remote
  /// dirties nothing, so the restore has to be scheduled with `afterNextFrame`
  /// or it may simply never run.
  Future<void> _openDirectory(CatalogListDef def, String sourceId) async {
    final restore = FocusManager.instance.primaryFocus;
    final sources = _sourcesFor(
      ref.read(catalogDefinitionsProvider).asData?.value ??
          const CatalogDefinitions(),
    );
    final label = sources
        .firstWhere(
          (s) => s.id == sourceId,
          orElse: () => CatalogSourceDef(id: sourceId, label: sourceId),
        )
        .label;

    final entry = await showDialog<CatalogDirectoryEntry>(
      context: context,
      barrierColor: Colors.black.withAlpha(160),
      builder: (_) => _ListDirectoryDialog(
        sourceId: sourceId,
        sourceLabel: label,
        definition: def,
        mediaType: widget.mediaType,
        current: widget.current,
        t: widget.t,
      ),
    );

    if (!mounted) return;

    if (entry == null) {
      // Cancelled — put focus back where it was rather than leaving it nowhere.
      afterNextFrame((_) {
        if (mounted && restore?.context != null) {
          _focusSettingsNode(context, restore!);
        }
      });
      return;
    }

    Navigator.of(context).pop(
      WidgetConfig(
        source: sourceId,
        provider: sourceId,
        category: def.id,
        // The entry's own name, not the bucket's — the row should read
        // "A24", not "Curated Lists".
        title: entry.title,
        params: {...?def.params, ...?entry.params}
          ..removeWhere((_, value) => value == null),
      ),
    );
  }

  List<_CatalogDialogPosition> _positionsFor(
    Map<String, List<CatalogListDef>> groups,
    List<CatalogListDef> lists,
  ) {
    final positions = <_CatalogDialogPosition>[];
    var groupIndex = 0;
    for (final entry in groups.entries) {
      for (var i = 0; i < entry.value.length; i++) {
        final def = entry.value[i];
        final globalIndex = lists.indexWhere((l) => l.id == def.id);
        if (globalIndex < 0) continue;
        positions.add(
          _CatalogDialogPosition(
            globalIndex: globalIndex,
            groupIndex: groupIndex,
            indexInGroup: i,
            row: i ~/ 2,
            column: i % 2,
          ),
        );
      }
      groupIndex += 1;
    }
    return positions;
  }

  bool _focusCatalogIndex(int index) {
    if (index < 0 || index >= _cardFocusNodes.length) return false;
    return _focusSettingsNode(context, _cardFocusNodes[index]);
  }

  bool _focusSourceTab(int index) {
    if (index < 0 || index >= _sourceFocusNodes.length) return false;
    return _focusSettingsNode(context, _sourceFocusNodes[index]);
  }

  _CatalogDialogPosition? _positionForIndex(
    List<_CatalogDialogPosition> positions,
    int index,
  ) {
    for (final position in positions) {
      if (position.globalIndex == index) return position;
    }
    return null;
  }

  _CatalogDialogPosition? _positionAt(
    List<_CatalogDialogPosition> positions, {
    required int groupIndex,
    required int row,
    required int column,
  }) {
    for (final position in positions) {
      if (position.groupIndex == groupIndex &&
          position.row == row &&
          position.column == column) {
        return position;
      }
    }
    return null;
  }

  _CatalogDialogPosition? _firstInNextGroup(
    List<_CatalogDialogPosition> positions,
    int groupIndex,
    int column,
  ) {
    final maxGroup = positions.fold<int>(
      -1,
      (max, position) => position.groupIndex > max ? position.groupIndex : max,
    );
    for (var group = groupIndex + 1; group <= maxGroup; group++) {
      final sameColumn = _positionAt(
        positions,
        groupIndex: group,
        row: 0,
        column: column,
      );
      if (sameColumn != null) return sameColumn;
      final fallback = _positionAt(
        positions,
        groupIndex: group,
        row: 0,
        column: 0,
      );
      if (fallback != null) return fallback;
    }
    return null;
  }

  _CatalogDialogPosition? _lastInPreviousGroup(
    List<_CatalogDialogPosition> positions,
    int groupIndex,
    int column,
  ) {
    for (var group = groupIndex - 1; group >= 0; group--) {
      final groupItems = positions
          .where((position) => position.groupIndex == group)
          .toList();
      if (groupItems.isEmpty) continue;
      final lastRow = groupItems.fold<int>(
        0,
        (max, position) => position.row > max ? position.row : max,
      );
      final sameColumn = _positionAt(
        positions,
        groupIndex: group,
        row: lastRow,
        column: column,
      );
      if (sameColumn != null) return sameColumn;
      final fallback = _positionAt(
        positions,
        groupIndex: group,
        row: lastRow,
        column: 0,
      );
      if (fallback != null) return fallback;
    }
    return null;
  }

  void _scrollDialog(double direction) {
    if (!_dialogScrollController.hasClients) return;
    final position = _dialogScrollController.position;
    final next =
        (position.pixels + position.viewportDimension * 0.85 * direction).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        );
    position.animateTo(
      next,
      duration: _settingsScrollDuration(context),
      curve: Curves.easeOutCubic,
    );
  }

  bool _focusNearestSecondColumnFromRail(
    List<_CatalogDialogPosition> positions,
  ) {
    final railContext = _dialogScrollRailFocusNode.context;
    final railBox = railContext?.findRenderObject();
    final railCenter = railBox is RenderBox && railBox.hasSize
        ? railBox.localToGlobal(railBox.size.center(Offset.zero)).dy
        : MediaQuery.sizeOf(context).height / 2;

    _CatalogDialogPosition? best;
    var bestDistance = double.infinity;
    for (final position in positions.where(
      (position) => position.column == 1,
    )) {
      if (position.globalIndex >= _cardFocusNodes.length) continue;
      final nodeContext = _cardFocusNodes[position.globalIndex].context;
      if (nodeContext == null) continue;
      final box = nodeContext.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      final center = box.localToGlobal(box.size.center(Offset.zero));
      final distance = (center.dy - railCenter).abs();
      if (distance < bestDistance) {
        best = position;
        bestDistance = distance;
      }
    }
    if (best != null) return _focusCatalogIndex(best.globalIndex);
    return positions.isEmpty
        ? true
        : _focusCatalogIndex(positions.last.globalIndex);
  }

  bool _dialogScrollRailDirection(
    List<_CatalogDialogPosition> positions,
    TraversalDirection direction,
  ) {
    if (direction == TraversalDirection.up) {
      _scrollDialog(-1);
      return true;
    }
    if (direction == TraversalDirection.down) {
      _scrollDialog(1);
      return true;
    }
    if (direction == TraversalDirection.left) {
      return _focusNearestSecondColumnFromRail(positions);
    }
    if (direction == TraversalDirection.right) return true;
    return false;
  }

  bool _closeDirection(int activeTabIndex, TraversalDirection direction) {
    if (direction == TraversalDirection.down ||
        direction == TraversalDirection.left) {
      _focusSourceTab(activeTabIndex);
      return true;
    }
    return true;
  }

  /// Traversal across the source tabs.
  ///
  /// Index-based rather than the old hardcoded tmdb/trakt pair, so the row works
  /// unchanged whether there are two tabs or six.
  bool _sourceTabDirection(
    int index,
    List<CatalogListDef> lists,
    List<_CatalogDialogPosition> positions,
    TraversalDirection direction,
  ) {
    if (direction == TraversalDirection.up) {
      _focusSettingsNode(context, _closeFocusNode);
      return true;
    }
    if (direction == TraversalDirection.down) {
      // Land on the row's current selection when this tab holds it, so opening
      // the dialog and pressing Down shows you what you already picked.
      final selected = positions.indexWhere(
        (position) => lists[position.globalIndex].id == widget.current.category,
      );
      final target = selected >= 0
          ? positions[selected].globalIndex
          : (positions.isEmpty ? -1 : positions.first.globalIndex);
      _focusCatalogIndex(target);
      return true;
    }
    if (direction == TraversalDirection.left) {
      if (index > 0) _focusSourceTab(index - 1);
      return true;
    }
    if (direction == TraversalDirection.right) {
      if (index < _sourceFocusNodes.length - 1) {
        _focusSourceTab(index + 1);
      } else {
        _focusSettingsNode(context, _dialogScrollRailFocusNode);
      }
      return true;
    }
    return true;
  }

  bool _cardDirection(
    int index,
    int activeTabIndex,
    List<_CatalogDialogPosition> positions,
    TraversalDirection direction,
  ) {
    final current = _positionForIndex(positions, index);
    if (current == null) return true;

    if (direction == TraversalDirection.up) {
      final sameGroupTarget = _positionAt(
        positions,
        groupIndex: current.groupIndex,
        row: current.row - 1,
        column: current.column,
      );
      final target =
          sameGroupTarget ??
          (current.row == 0
              ? _lastInPreviousGroup(
                  positions,
                  current.groupIndex,
                  current.column,
                )
              : null);
      if (target != null) {
        return _focusCatalogIndex(target.globalIndex);
      }
      _focusSourceTab(activeTabIndex);
      return true;
    }

    if (direction == TraversalDirection.down) {
      final sameGroupTarget = _positionAt(
        positions,
        groupIndex: current.groupIndex,
        row: current.row + 1,
        column: current.column,
      );
      final target =
          sameGroupTarget ??
          _firstInNextGroup(positions, current.groupIndex, current.column);
      if (target != null) _focusCatalogIndex(target.globalIndex);
      return true;
    }

    if (direction == TraversalDirection.left) {
      final target = current.column == 1
          ? _positionAt(
              positions,
              groupIndex: current.groupIndex,
              row: current.row,
              column: 0,
            )
          : null;
      if (target != null) _focusCatalogIndex(target.globalIndex);
      return true;
    }

    if (direction == TraversalDirection.right) {
      final target = current.column == 0
          ? _positionAt(
              positions,
              groupIndex: current.groupIndex,
              row: current.row,
              column: 1,
            )
          : null;
      if (target != null) {
        _focusCatalogIndex(target.globalIndex);
      } else {
        _focusSettingsNode(context, _dialogScrollRailFocusNode);
      }
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final modalScale = MediaQuery.textScalerOf(context).scale(1);
    final isTv = widget.t.isTV;
    final defsAsync = ref.watch(catalogDefinitionsProvider);
    final defs = defsAsync.asData?.value ?? const CatalogDefinitions();

    final sources = _sourcesFor(defs);
    final activeSource = _activeSource(sources);
    final activeTabIndex = sources.indexWhere((s) => s.id == activeSource);
    final lists = _listsFor(sources, activeSource);
    final groups = _grouped(lists);
    final positions = _positionsFor(groups, lists);

    _syncNodes(
      _sourceFocusNodes,
      sources.length,
      'SettingsCatalogDialogSource',
    );
    _syncNodes(_cardFocusNodes, lists.length, 'SettingsCatalogDialogCard');

    return Dialog(
      backgroundColor: Colors.transparent,
      // Matches Tauri: clamp(520px, 54vw, 760px) — centre with generous vertical room
      insetPadding: EdgeInsets.symmetric(
        horizontal: ((size.width - 760) / 2).clamp(24.0, double.infinity),
        vertical: (size.height * 0.06).clamp(32.0, 60.0),
      ),
      child: TvModalChromeScale(
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                Navigator.of(context).pop(),
            const SingleActivator(LogicalKeyboardKey.goBack): () =>
                Navigator.of(context).pop(),
            const SingleActivator(LogicalKeyboardKey.browserBack): () =>
                Navigator.of(context).pop(),
          },
          child: DpadRegion(
            memoryKey: 'settings-catalog-config-dialog',
            horizontalEdge: DpadEdgeBehavior.stop,
            verticalEdge: DpadEdgeBehavior.stop,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 760,
                maxHeight: size.height * 0.88 / modalScale,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF15151E),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withAlpha(isTv ? 46 : 20),
                  ),
                  // A 40px-blur drop shadow is a full extra raster pass behind
                  // a full-screen modal, repeated every frame the grid scrolls.
                  // Dropped on TV; the modal already reads as a layer thanks to
                  // the dimmed barrier and its border.
                  boxShadow: isTv
                      ? null
                      : [
                          BoxShadow(
                            color: Colors.black.withAlpha(180),
                            blurRadius: 40,
                            spreadRadius: 4,
                          ),
                        ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Dialog header
                    Container(
                      padding: const EdgeInsets.fromLTRB(22, 20, 16, 18),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: Colors.white.withAlpha(18)),
                        ),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF0DB2E2), Color(0xFF0A8FBA)],
                        ),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(16),
                          topRight: Radius.circular(16),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: Colors.white.withAlpha(25),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.tune,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Configure Widget ${widget.widgetIndex + 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${widget.mediaType == 'movies' ? 'Movie' : 'Show'} catalog — pick any list to assign it',
                                  style: TextStyle(
                                    // Near-solid: this sits on the accent
                                    // gradient and was the least legible line
                                    // in the modal from across a room.
                                    color: Colors.white.withAlpha(235),
                                    fontSize: isTv ? 14 : 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          WarpDpadButton(
                            tokens: widget.t,
                            focusNode: _closeFocusNode,
                            onDirection: (d) =>
                                _closeDirection(activeTabIndex, d),
                            onSelect: () => Navigator.of(context).pop(),
                            padding: const EdgeInsets.all(6),
                            backgroundColor: Colors.white.withAlpha(20),
                            borderColor: Colors.transparent,
                            focusBackgroundColor: const Color(0x330DB2E2),
                            focusBorderColor: Colors.white,
                            borderRadius: 6,
                            child: const Icon(
                              Icons.close,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Source tabs — one per catalog source that has lists for
                    // this media type. Scrolls horizontally: with several
                    // plugins installed these no longer fit as equal Expandeds.
                    if (sources.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (var i = 0; i < sources.length; i++) ...[
                                if (i > 0) const SizedBox(width: 8),
                                _SourceTab(
                                  label: sources[i].label,
                                  isActive: sources[i].id == activeSource,
                                  t: widget.t,
                                  focusNode: _sourceFocusNodes[i],
                                  autofocus: sources[i].id == activeSource,
                                  onDirection: (d) => _sourceTabDirection(
                                    i,
                                    lists,
                                    positions,
                                    d,
                                  ),
                                  onSelect: () =>
                                      setState(() => _sourceId = sources[i].id),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),

                    // Grouped catalog grid — scrollable
                    Flexible(
                      child: defsAsync.isLoading && sources.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(40),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: Color(0xFF0DB2E2),
                                ),
                              ),
                            )
                          : lists.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(40),
                              child: Center(
                                child: Text(
                                  defsAsync.hasError
                                      ? 'Could not load catalog sources.'
                                      : 'No lists available for '
                                            '${widget.mediaType == 'movies' ? 'movies' : 'shows'}.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withAlpha(210),
                                    fontSize: isTv ? 15 : 13,
                                  ),
                                ),
                              ),
                            )
                          : Row(
                              children: [
                                Expanded(
                                  child: SingleChildScrollView(
                                    controller: _dialogScrollController,
                                    padding: const EdgeInsets.all(20),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: groups.entries.map((entry) {
                                        final items = entry.value;
                                        final label = catalogGroupLabel(
                                          entry.key,
                                        );
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 20,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              // Group header
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  bottom: 10,
                                                ),
                                                child: Text(
                                                  '$label(${items.length})',
                                                  style: TextStyle(
                                                    // Group headers are the
                                                    // scan targets when hunting
                                                    // for a genre; at alpha 100
                                                    // they vanished at TV
                                                    // viewing distance.
                                                    color: const Color(
                                                      0xFF6FD8F5,
                                                    ),
                                                    fontSize: isTv ? 13 : 11,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 1.1,
                                                  ),
                                                ),
                                              ),
                                              // 2-column grid
                                              GridView.builder(
                                                shrinkWrap: true,
                                                physics:
                                                    const NeverScrollableScrollPhysics(),
                                                gridDelegate:
                                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                                      crossAxisCount: 2,
                                                      crossAxisSpacing: 8,
                                                      mainAxisSpacing: 8,
                                                      childAspectRatio: 5.5,
                                                    ),
                                                itemCount: items.length,
                                                itemBuilder: (_, i) {
                                                  final globalIndex = lists
                                                      .indexWhere(
                                                        (def) =>
                                                            def.id ==
                                                            items[i].id,
                                                      );
                                                  final safeIndex =
                                                      globalIndex < 0
                                                      ? 0
                                                      : globalIndex;
                                                  return _CatalogCard(
                                                    def: items[i],
                                                    isSelected:
                                                        widget
                                                                .current
                                                                .sourceId ==
                                                            activeSource &&
                                                        widget
                                                                .current
                                                                .category ==
                                                            items[i].id,
                                                    onTap: () => _select(
                                                      items[i],
                                                      activeSource,
                                                    ),
                                                    t: widget.t,
                                                    focusNode:
                                                        safeIndex <
                                                            _cardFocusNodes
                                                                .length
                                                        ? _cardFocusNodes[safeIndex]
                                                        : null,
                                                    onDirection: (d) =>
                                                        _cardDirection(
                                                          safeIndex,
                                                          activeTabIndex,
                                                          positions,
                                                          d,
                                                        ),
                                                  );
                                                },
                                              ),
                                            ],
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                ),
                                _SettingsScrollRail(
                                  focusNode: _dialogScrollRailFocusNode,
                                  tokens: widget.t,
                                  onDirection: (d) =>
                                      _dialogScrollRailDirection(positions, d),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── One source tab across the top of the configure dialog ────────────────────

class _SourceTab extends StatelessWidget {
  final String label;
  final bool isActive;
  final WarpTokens t;
  final FocusNode focusNode;
  final bool autofocus;
  final DpadDirectionCallback onDirection;
  final VoidCallback onSelect;

  const _SourceTab({
    required this.label,
    required this.isActive,
    required this.t,
    required this.focusNode,
    required this.autofocus,
    required this.onDirection,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 140),
      child: WarpDpadButton(
        tokens: t,
        focusNode: focusNode,
        autofocus: autofocus,
        entry: autofocus,
        onDirection: onDirection,
        onSelect: onSelect,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
        backgroundColor: isActive
            ? const Color(0xFF0DB2E2).withAlpha(52)
            : Colors.white.withAlpha(t.isTV ? 20 : 8),
        borderColor: isActive
            ? const Color(0xFF0DB2E2).withAlpha(190)
            : Colors.white.withAlpha(t.isTV ? 46 : 15),
        borderRadius: 10,
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            // An inactive tab still has to be readable — it is how you know
            // which other sources exist.
            color: isActive
                ? const Color(0xFF7FE0FA)
                : Colors.white.withAlpha(t.isTV ? 190 : 120),
            fontSize: t.isTV ? 15 : 13,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

// ── Single catalog source card inside the dialog ──────────────────────────────

class _CatalogCard extends StatelessWidget {
  final CatalogListDef def;
  final bool isSelected;
  final VoidCallback onTap;
  final WarpTokens t;
  final FocusNode? focusNode;
  final DpadDirectionCallback? onDirection;

  const _CatalogCard({
    required this.def,
    required this.isSelected,
    required this.onTap,
    required this.t,
    this.focusNode,
    this.onDirection,
  });

  @override
  Widget build(BuildContext context) {
    return WarpDpadButton(
      tokens: t,
      focusNode: focusNode,
      onDirection: onDirection,
      onSelect: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      // Firmer fills and borders than the desktop defaults: at TV distance the
      // old alpha-8 fill on alpha-15 border made a card's edges guesswork.
      backgroundColor: isSelected
          ? const Color(0xFF0DB2E2).withAlpha(48)
          : Colors.white.withAlpha(t.isTV ? 20 : 8),
      borderColor: isSelected
          ? const Color(0xFF0DB2E2).withAlpha(190)
          : Colors.white.withAlpha(t.isTV ? 46 : 15),
      borderRadius: 10,
      child: SizedBox(
        width: double.infinity,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (isSelected)
              const Positioned(
                top: -2,
                right: -2,
                child: Icon(
                  Icons.check_circle,
                  color: Color(0xFF10B981),
                  size: 16,
                ),
              ),
            Padding(
              padding: EdgeInsets.only(
                left: isSelected ? 16 : 0,
                right: isSelected ? 18 : 0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    def.title,
                    style: TextStyle(
                      // A lighter accent than the fill colour: 0xFF0DB2E2 on a
                      // dark card is well under the contrast a TV needs.
                      color: isSelected
                          ? const Color(0xFF7FE0FA)
                          : Colors.white,
                      fontSize: t.isTV ? 15 : 13,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    // Descriptions are optional in the contract — a plugin need
                    // not write one for every list it publishes.
                    def.description ?? '',
                    style: TextStyle(
                      color: Colors.white.withAlpha(t.isTV ? 185 : 100),
                      fontSize: t.isTV ? 12 : 11,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Subtitles Panel
// ─────────────────────────────────────────────────────────────────────────────

class _SubtitlesPanel extends ConsumerWidget {
  final WarpTokens t;
  final FocusNode Function(String key) focusFor;
  final DpadDirectionCallback? Function(String key) directionFor;

  const _SubtitlesPanel({
    required this.t,
    required this.focusFor,
    required this.directionFor,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(subtitleLanguageProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle('Subtitles', t),
        const SizedBox(height: 8),
        Text(
          'Choose the language Warp uses for subtitle search and MX Player auto-loading.',
          style: TextStyle(color: Colors.white54, fontSize: t.fontSubtitle),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(8),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withAlpha(15)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Preferred subtitle language',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: t.fontBody,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'MX Player launches with up to five downloaded subtitle matches. The best match is enabled first.',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: t.fontSubtitle,
                ),
              ),
              const SizedBox(height: 14),
              for (final option in subtitleLanguageOptions) ...[
                _SubtitleLanguageButton(
                  option: option,
                  selected: selected == option.code,
                  t: t,
                  focusNode: focusFor('subtitles:language:${option.code}'),
                  onDirection: directionFor(
                    'subtitles:language:${option.code}',
                  ),
                  onTap: () {
                    ref
                        .read(subtitleLanguageProvider.notifier)
                        .update(option.code);
                    unawaited(saveSubtitleLanguage(option.code));
                  },
                ),
                if (option != subtitleLanguageOptions.last)
                  const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SubtitleLanguageButton extends StatelessWidget {
  final SubtitleLanguageOption option;
  final bool selected;
  final WarpTokens t;
  final FocusNode focusNode;
  final DpadDirectionCallback? onDirection;
  final VoidCallback onTap;

  const _SubtitleLanguageButton({
    required this.option,
    required this.selected,
    required this.t,
    required this.focusNode,
    required this.onDirection,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => WarpDpadButton(
    tokens: t,
    focusNode: focusNode,
    onDirection: onDirection,
    onSelect: onTap,
    backgroundColor: selected
        ? const Color(0xFF0DB2E2).withAlpha(26)
        : Colors.white.withAlpha(10),
    borderColor: selected
        ? const Color(0xFF0DB2E2).withAlpha(88)
        : Colors.white.withAlpha(22),
    focusBackgroundColor: const Color(0xFF0DB2E2).withAlpha(38),
    focusBorderColor: const Color(0xFF78F4FF),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Row(
      children: [
        Icon(
          selected ? Icons.radio_button_checked : Icons.radio_button_off,
          color: selected ? const Color(0xFF78F4FF) : Colors.white54,
          size: 20,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            option.label,
            style: TextStyle(
              color: selected ? Colors.white : Colors.white70,
              fontSize: t.fontBody,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
        Text(
          option.code.toUpperCase(),
          style: TextStyle(
            color: Colors.white38,
            fontSize: t.fontSubtitle,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// General Panel (was About)
// ─────────────────────────────────────────────────────────────────────────────

class _GeneralPanel extends StatelessWidget {
  final WarpTokens t;
  const _GeneralPanel({required this.t});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle('General', t),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(8),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withAlpha(15)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Warp MediaCenter',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: t.fontHeading,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Flutter client (macOS/Linux/Windows/Android TV)',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: t.fontSubtitle,
                ),
              ),
              const SizedBox(height: 16),
              _InfoRow(label: 'Version', value: 'v1.0.0', t: t),
              _InfoRow(label: 'Backend', value: 'FastAPI + Python', t: t),
              _InfoRow(label: 'Video', value: 'libmpv via media_kit', t: t),
              _InfoRow(
                label: 'Auth',
                value: 'Device flow (Trakt + RealDebrid)',
                t: t,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared sub-widgets
// ─────────────────────────────────────────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  final String text;
  final WarpTokens t;
  const _SectionTitle(this.text, this.t);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: Colors.white,
        fontSize: t.fontSection,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _ConnectedBox extends StatelessWidget {
  final String provider;
  final String? detail;
  final VoidCallback onDisconnect;
  final WarpTokens t;
  final FocusNode? focusNode;
  final DpadDirectionCallback? onDirection;

  const _ConnectedBox({
    required this.provider,
    required this.detail,
    required this.onDisconnect,
    required this.t,
    this.focusNode,
    this.onDirection,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF10B981).withAlpha(20),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF10B981).withAlpha(60)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_outline,
            color: Color(0xFF10B981),
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Connected to $provider',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: t.fontBody,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (detail != null)
                  Text(
                    detail!,
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: t.fontSubtitle,
                    ),
                  ),
              ],
            ),
          ),
          WarpDpadButton(
            tokens: t,
            focusNode: focusNode,
            onDirection: onDirection,
            onSelect: onDisconnect,
            backgroundColor: Colors.redAccent.withAlpha(16),
            focusBackgroundColor: Colors.redAccent.withAlpha(32),
            borderColor: Colors.redAccent.withAlpha(50),
            focusBorderColor: Colors.redAccent,
            child: const Text(
              'Disconnect',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeviceFlowBox extends StatelessWidget {
  final TraktAuthStartResponse flow;
  final WarpTokens t;

  const _DeviceFlowBox({required this.flow, required this.t});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withAlpha(20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Connect your Trakt account:',
            style: TextStyle(color: Colors.white70, fontSize: t.fontBody),
          ),
          const SizedBox(height: 14),
          Text(
            '1. Visit:',
            style: TextStyle(color: Colors.white38, fontSize: t.fontSubtitle),
          ),
          const SizedBox(height: 4),
          SelectableText(
            flow.verificationUrl,
            style: const TextStyle(color: Color(0xFF0DB2E2), fontSize: 14),
          ),
          const SizedBox(height: 12),
          Text(
            '2. Enter code:',
            style: TextStyle(color: Colors.white38, fontSize: t.fontSubtitle),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF0DB2E2).withAlpha(20),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              flow.userCode,
              style: const TextStyle(
                color: Color(0xFF0DB2E2),
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: 4,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const SizedBox(
                width: 2,
                height: 2,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color: Color(0xFF0DB2E2),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Waiting for authorisation…',
                style: TextStyle(
                  color: Colors.white38,
                  fontSize: t.fontSubtitle,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DebridFlowBox extends StatelessWidget {
  final Map<String, dynamic> data;
  final WarpTokens t;

  const _DebridFlowBox({required this.data, required this.t});

  @override
  Widget build(BuildContext context) {
    final verUrl = data['verification_url'] as String? ?? '';
    final code =
        data['user_code'] as String? ?? data['device_code'] as String? ?? '';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withAlpha(20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Connect your Real-Debrid account:',
            style: TextStyle(color: Colors.white70, fontSize: t.fontBody),
          ),
          const SizedBox(height: 14),
          Text(
            '1. Visit:',
            style: TextStyle(color: Colors.white38, fontSize: t.fontSubtitle),
          ),
          const SizedBox(height: 4),
          SelectableText(
            verUrl,
            style: const TextStyle(color: Color(0xFF0DB2E2), fontSize: 14),
          ),
          const SizedBox(height: 12),
          Text(
            '2. Enter code:',
            style: TextStyle(color: Colors.white38, fontSize: t.fontSubtitle),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF0DB2E2).withAlpha(20),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              code,
              style: const TextStyle(
                color: Color(0xFF0DB2E2),
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: 4,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const SizedBox(
                width: 2,
                height: 2,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color: Color(0xFF0DB2E2),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Waiting for authorisation…',
                style: TextStyle(
                  color: Colors.white38,
                  fontSize: t.fontSubtitle,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final WarpTokens t;
  final bool accent;
  final FocusNode? focusNode;
  final DpadDirectionCallback? onDirection;

  const _ActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.t,
    this.accent = true,
    this.focusNode,
    this.onDirection,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    final fg = disabled
        ? Colors.white30
        : (accent ? const Color(0xFF0DB2E2) : Colors.white.withAlpha(180));
    final bg = disabled
        ? Colors.white.withAlpha(10)
        : (accent
              ? const Color(0xFF0DB2E2).withAlpha(30)
              : Colors.white.withAlpha(10));
    final border = disabled
        ? Colors.white.withAlpha(20)
        : (accent
              ? const Color(0xFF0DB2E2).withAlpha(80)
              : Colors.white.withAlpha(30));

    return WarpDpadButton(
      tokens: t,
      focusNode: focusNode,
      onDirection: onDirection,
      enabled: !disabled,
      onSelect: onTap ?? () {},
      backgroundColor: bg,
      borderColor: border,
      focusBackgroundColor: accent
          ? const Color(0xFF0DB2E2).withAlpha(45)
          : Colors.white.withAlpha(18),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: fg, size: 18),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: t.fontBody,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final WarpTokens t;

  const _InfoRow({required this.label, required this.value, required this.t});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(color: Colors.white38, fontSize: t.fontSubtitle),
            ),
          ),
          Text(
            value,
            style: TextStyle(color: Colors.white70, fontSize: t.fontSubtitle),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// List directory browser — the second modal
// ─────────────────────────────────────────────────────────────────────────────

/// Browses one directory of lists and returns the entry the user picks.
///
/// Opened from [_ConfigureWidgetDialog] when the selected def is a *directory*
/// rather than a list. Sits on top of that dialog, which stays mounted
/// underneath — the precedent is `FileBrowserModal` opened from `ScanDialog`.
///
/// Single-column by design: list names run long ("Top Watched Movies of The
/// Week / Weekly Updated"), and the outer dialog's two-column card grid
/// truncates them to uselessness.
class _ListDirectoryDialog extends ConsumerStatefulWidget {
  final String sourceId;
  final String sourceLabel;
  final CatalogListDef definition;
  final String mediaType; // 'movies' | 'shows'
  final WidgetConfig current;
  final WarpTokens t;

  const _ListDirectoryDialog({
    required this.sourceId,
    required this.sourceLabel,
    required this.definition,
    required this.mediaType,
    required this.current,
    required this.t,
  });

  @override
  ConsumerState<_ListDirectoryDialog> createState() =>
      _ListDirectoryDialogState();
}

class _ListDirectoryDialogState extends ConsumerState<_ListDirectoryDialog>
    with WidgetsBindingObserver, ModalFocusRestore<_ListDirectoryDialog> {
  /// Accumulated across pages — Load More appends rather than replacing.
  final List<CatalogDirectoryEntry> _entries = [];
  final List<FocusNode> _entryFocusNodes = [];
  final _closeFocusNode = FocusNode(debugLabel: 'CatalogDirectoryClose');
  final _loadMoreFocusNode = FocusNode(debugLabel: 'CatalogDirectoryLoadMore');
  final _scrollController = ScrollController();

  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int? _total;

  String get _wireMediaType => widget.mediaType == 'movies' ? 'movie' : 'show';

  @override
  void initState() {
    super.initState();
    _load(1);
  }

  @override
  void dispose() {
    _closeFocusNode.dispose();
    _loadMoreFocusNode.dispose();
    _scrollController.dispose();
    for (final node in _entryFocusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _syncEntryNodes(int length) {
    while (_entryFocusNodes.length > length) {
      _entryFocusNodes.removeLast().dispose();
    }
    while (_entryFocusNodes.length < length) {
      _entryFocusNodes.add(
        FocusNode(
          debugLabel: 'CatalogDirectoryEntry-${_entryFocusNodes.length}',
        ),
      );
    }
  }

  Future<void> _load(int page) async {
    try {
      final result = await ref.read(
        catalogDirectoryProvider(
          source: widget.sourceId,
          directoryId: widget.definition.id,
          mediaType: _wireMediaType,
          page: page,
        ).future,
      );
      if (!mounted) return;
      setState(() {
        if (page == 1) {
          _entries
            ..clear()
            ..addAll(result.entries);
        } else {
          _entries.addAll(result.entries);
        }
        _page = page;
        _hasMore = result.hasMore;
        _total = result.total;
        _loading = false;
        _error = result.entries.isEmpty && page == 1
            ? 'This list source returned nothing. Check the plugin\'s settings.'
            : null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (page == 1) _error = 'Could not load lists. Is the backend running?';
      });
    }
  }

  /// Which entry should hold focus when the browser opens.
  ///
  /// The list this row already points at, else the first. Declared rather than
  /// requested imperatively after load: an explicit `requestFocus` races the
  /// layout of the very nodes it targets, and the close button — first
  /// focusable in tree order — wins that race.
  int get _initialEntryIndex {
    if (_entries.isEmpty) return -1;
    final currentParams = widget.current.params ?? const {};
    final index = _entries.indexWhere((e) => _isCurrent(e, currentParams));
    return index < 0 ? 0 : index;
  }

  Future<void> _loadMore() async {
    // The latch guards a D-pad repeat, which fires far faster than a request
    // returns; `_hasMore` stops the button re-arming on an exhausted directory.
    if (_loadingMore || !_hasMore) return;
    final firstNewIndex = _entries.length;
    setState(() => _loadingMore = true);
    await _load(_page + 1);
    if (!mounted) return;
    setState(() => _loadingMore = false);
    afterNextFrame((_) {
      if (!mounted) return;
      if (firstNewIndex < _entryFocusNodes.length) {
        _focusSettingsNode(context, _entryFocusNodes[firstNewIndex]);
      }
    });
  }

  void _select(CatalogDirectoryEntry entry) {
    Navigator.of(context).pop(entry);
  }

  // ── D-pad ────────────────────────────────────────────────────────────────
  //
  // Same rows-derived model the Catalog panel uses: one function produces both
  // the render order and the traversal grid, so the two cannot drift. Every
  // focus bug in this project has come from those two disagreeing.

  List<List<String>> _directoryRows() => [
    for (var i = 0; i < _entries.length; i++) ['dir:entry:$i'],
    if (_hasMore) ['dir:loadMore'],
    ['dir:close'],
  ];

  FocusNode _nodeFor(String key) {
    if (key == 'dir:close') return _closeFocusNode;
    if (key == 'dir:loadMore') return _loadMoreFocusNode;
    final index = int.tryParse(key.split(':').last) ?? -1;
    if (index >= 0 && index < _entryFocusNodes.length) {
      return _entryFocusNodes[index];
    }
    return _closeFocusNode;
  }

  bool _focusMounted(FocusNode node) {
    if (node.context == null) return false;
    return _focusSettingsNode(context, node);
  }

  DpadDirectionCallback _directionFor(String key) {
    return (TraversalDirection direction) => resolveGridDirection(
      rows: _directoryRows(),
      key: key,
      direction: direction,
      focusFor: _nodeFor,
      focusMounted: _focusMounted,
      // Left and Right both stay inside: this modal is a single column with
      // nowhere sideways to go, and letting focus escape would drop the user
      // behind the dialog they are looking at.
      onFocusLeft: () => true,
      onFocusRight: () => true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final size = MediaQuery.sizeOf(context);
    final modalScale = MediaQuery.textScalerOf(context).scale(1);
    final isTv = t.isTV;

    _syncEntryNodes(_entries.length);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: ((size.width - 720) / 2).clamp(24.0, double.infinity),
        vertical: (size.height * 0.06).clamp(32.0, 60.0),
      ),
      child: TvModalChromeScale(
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                Navigator.of(context).pop(),
            const SingleActivator(LogicalKeyboardKey.goBack): () =>
                Navigator.of(context).pop(),
            const SingleActivator(LogicalKeyboardKey.browserBack): () =>
                Navigator.of(context).pop(),
          },
          child: DpadRegion(
            // A memoryKey distinct from the outer dialog's is what keeps the two
            // regions' focus memory separate; sharing one would have this modal
            // restore focus onto a card belonging to the dialog underneath.
            memoryKey: 'settings-catalog-list-directory',
            horizontalEdge: DpadEdgeBehavior.stop,
            verticalEdge: DpadEdgeBehavior.stop,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 720,
                maxHeight: size.height * 0.88 / modalScale,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF15151E),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withAlpha(isTv ? 46 : 20),
                  ),
                  boxShadow: isTv
                      ? null
                      : [
                          BoxShadow(
                            color: Colors.black.withAlpha(180),
                            blurRadius: 40,
                            spreadRadius: 4,
                          ),
                        ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(t, isTv),
                    Flexible(child: _buildBody(t, isTv)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(WarpTokens t, bool isTv) {
    final count = _total ?? _entries.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 16, 18),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.white.withAlpha(18))),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0DB2E2), Color(0xFF0A8FBA)],
        ),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(25),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.list_alt_outlined,
              color: Colors.white,
              size: 16,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.definition.title,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isTv ? 18 : 16,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${widget.sourceLabel} · $count list${count == 1 ? '' : 's'} — pick one to assign',
                  style: TextStyle(
                    color: Colors.white.withAlpha(235),
                    fontSize: isTv ? 14 : 12,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          WarpDpadButton(
            tokens: widget.t,
            focusNode: _closeFocusNode,
            onDirection: _directionFor('dir:close'),
            onSelect: () => Navigator.of(context).pop(),
            padding: const EdgeInsets.all(6),
            backgroundColor: Colors.white.withAlpha(20),
            borderColor: Colors.transparent,
            focusBackgroundColor: const Color(0x330DB2E2),
            focusBorderColor: Colors.white,
            borderRadius: 6,
            child: const Icon(Icons.close, color: Colors.white, size: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(WarpTokens t, bool isTv) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(48),
        child: Center(
          child: CircularProgressIndicator(color: Color(0xFF0DB2E2)),
        ),
      );
    }
    if (_error != null && _entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(40),
        child: Center(
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withAlpha(210),
              fontSize: isTv ? 15 : 13,
            ),
          ),
        ),
      );
    }

    final currentParams = widget.current.params ?? const {};
    final initialIndex = _initialEntryIndex;
    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < _entries.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            _DirectoryRow(
              entry: _entries[i],
              isSelected: _isCurrent(_entries[i], currentParams),
              autofocus: i == initialIndex,
              t: t,
              focusNode: _entryFocusNodes[i],
              onDirection: _directionFor('dir:entry:$i'),
              onSelect: () => _select(_entries[i]),
            ),
          ],
          if (_hasMore) ...[
            const SizedBox(height: 10),
            _ActionButton(
              label: _loadingMore ? 'Loading…' : 'Load More',
              icon: Icons.expand_more,
              onTap: _loadingMore ? null : _loadMore,
              t: t,
              accent: false,
              focusNode: _loadMoreFocusNode,
              onDirection: _directionFor('dir:loadMore'),
            ),
          ],
        ],
      ),
    );
  }

  bool _isCurrent(CatalogDirectoryEntry entry, Map<String, dynamic> current) {
    final p = entry.params ?? const {};
    if (p.isEmpty || current.isEmpty) return false;
    return p.entries.every((kv) => current[kv.key] == kv.value);
  }
}

/// One list row inside the directory browser.
class _DirectoryRow extends StatelessWidget {
  final CatalogDirectoryEntry entry;
  final bool isSelected;
  final bool autofocus;
  final WarpTokens t;
  final FocusNode focusNode;
  final DpadDirectionCallback onDirection;
  final VoidCallback onSelect;

  const _DirectoryRow({
    required this.entry,
    required this.isSelected,
    required this.autofocus,
    required this.t,
    required this.focusNode,
    required this.onDirection,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final isTv = t.isTV;
    return WarpDpadButton(
      tokens: t,
      focusNode: focusNode,
      autofocus: autofocus,
      entry: autofocus,
      onDirection: onDirection,
      onSelect: onSelect,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      backgroundColor: isSelected
          ? const Color(0xFF0DB2E2).withAlpha(48)
          : Colors.white.withAlpha(isTv ? 20 : 8),
      borderColor: isSelected
          ? const Color(0xFF0DB2E2).withAlpha(190)
          : Colors.white.withAlpha(isTv ? 46 : 15),
      borderRadius: 10,
      child: SizedBox(
        width: double.infinity,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    entry.title,
                    style: TextStyle(
                      color: isSelected
                          ? const Color(0xFF7FE0FA)
                          : Colors.white,
                      fontSize: isTv ? 15 : 13,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (entry.subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      entry.subtitle!,
                      style: TextStyle(
                        color: Colors.white.withAlpha(isTv ? 185 : 100),
                        fontSize: isTv ? 12 : 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (isSelected)
              const Padding(
                padding: EdgeInsets.only(left: 10),
                child: Icon(
                  Icons.check_circle,
                  color: Color(0xFF10B981),
                  size: 16,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
