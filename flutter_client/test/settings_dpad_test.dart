import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:warp_mediacenter_client/api/api_client.dart';
import 'package:warp_mediacenter_client/main.dart';
import 'package:warp_mediacenter_client/theme/warp_tokens.dart';

// ─────────────────────────────────────────────────────────────────────────────
// D-pad traversal on the Settings page, driven by real arrow keys against the
// real router, sidebar and Catalog panel — only the HTTP transport is faked.
//
// The Catalog panel's rows are variable-length and its sidebar gains a section
// per installed plugin, so both its focus-key set and its traversal grid are now
// computed rather than written out. That is exactly the kind of thing that is
// easy to reason about incorrectly: `_reapFocusNodes` disposes any node whose
// key is not in the live set, so a rows model that disagrees with the widget
// tree by one entry produces a control the remote simply cannot reach — and it
// looks fine on screen.
//
// Reading where FocusManager actually lands after a real keypress is the only
// account of that which cannot be argued with.
// ─────────────────────────────────────────────────────────────────────────────

Map<String, dynamic> _list(
  String id,
  String title, {
  String group = 'standard',
  List<String> mediaTypes = const ['movie', 'show'],
}) => {
  'id': id,
  'title': title,
  'media_types': mediaTypes,
  'group': group,
  'supports_pagination': true,
  'page_size': 20,
};

Map<String, dynamic> _widget(String category, String title) => {
  'source': 'tmdb',
  'provider': 'tmdb',
  'category': category,
  'title': title,
};

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter({required this.widgetCount, required this.withPlugin});

  int widgetCount;
  bool withPlugin;

  /// Every request the app made, as "METHOD path".  A mutation that never
  /// leaves the client is indistinguishable on screen from one that failed
  /// upstream, so the only honest assertion is whether the call was issued.
  final List<String> requests = <String>[];

  /// Latency for mutations.  Zero is the *unrealistic* case: it lets a
  /// pending-state rebuild resolve inside one microtask, so a control that
  /// vanishes while its request is in flight never renders as missing and a
  /// focus loss caused by that gap cannot be observed.  Real hardware always
  /// has this gap.
  Duration mutationDelay = Duration.zero;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    requests.add('${options.method} $path');
    if (options.method != 'GET' && mutationDelay > Duration.zero) {
      await Future<void>.delayed(mutationDelay);
    }
    Object payload = <String, dynamic>{};

    if (path == '/api/v1/settings/widgets') {
      final rows = [
        {
          'source': 'warp',
          'provider': 'warp',
          'category': 'continue_watching',
          'title': 'Continue Watching',
        },
        for (var i = 1; i < widgetCount; i++) _widget('list_$i', 'List $i'),
      ];
      payload = {
        'movies': rows,
        'shows': rows,
        'min_widgets': 1,
        'max_widgets': 10,
      };
    } else if (path == '/api/v1/catalog/definitions') {
      payload = {
        'sources': [
          {
            'id': 'tmdb',
            'label': 'TMDb',
            'kind': 'builtin',
            'lists': [
              _list('list_0', 'List 0'),
              _list('list_1', 'List 1'),
              _list('genre_27', 'Horror', group: 'genre'),
              {
                ..._list('curated', 'Curated Lists'),
                'directory': true,
                'params': {'list_id': null},
              },
            ],
          },
          {
            'id': 'warp',
            'label': 'My Library',
            'kind': 'builtin',
            'lists': [
              _list('continue_watching', 'Continue Watching'),
              _list('based_on_watched', 'Based on What You Watched'),
            ],
          },
          if (withPlugin)
            {
              'id': 'simkl-catalog',
              'label': 'Simkl Catalogs',
              'kind': 'plugin',
              'icon': 'grid_view_outlined',
              'lists': [_list('trending_week', 'Trending This Week')],
            },
        ],
      };
    } else if (path == '/api/v1/plugins/categories') {
      // The real shape: four categories, most of them empty, and the catalog
      // plugins grouped under `catalog` rather than all in one bucket. The
      // empty categories are not filler — each still renders a header and an
      // Install button, so they are rows the D-pad has to cross to reach the
      // plugins below them.
      Map<String, dynamic> plugin(
        String id,
        String category,
        String name, {
        required String icon,
        String authKind = 'none',
        bool exclusive = false,
      }) => {
        'plugin_id': id,
        'category': category,
        'name': name,
        'version': '1.0.0',
        'enabled': true,
        'exclusive': exclusive,
        'has_settings': true,
        'auth_kind': authKind,
        'icon': icon,
        'description': '$name description',
        'capabilities': const <String>[],
        'auth': authKind == 'none'
            ? {'required': false, 'connected': true}
            : {'required': true, 'connected': true},
      };

      payload = {
        'categories': [
          {
            'id': 'tracker',
            'label': 'Trackers',
            'description': 'Watch state',
            'exclusive': true,
            'active_plugin_id': withPlugin ? 'simkl-tracker' : null,
            'installed': withPlugin
                ? [
                    plugin(
                      'simkl-tracker',
                      'tracker',
                      'Simkl',
                      icon: 'sync_outlined',
                      authKind: 'custom',
                      exclusive: true,
                    ),
                  ]
                : <Map<String, dynamic>>[],
          },
          {
            'id': 'provider',
            'label': 'Providers',
            'description': 'Stream sources',
            'exclusive': false,
            'active_plugin_id': null,
            'installed': <Map<String, dynamic>>[],
          },
          {
            'id': 'catalog',
            'label': 'Catalogs',
            'description': 'Browse rows',
            'exclusive': false,
            'active_plugin_id': null,
            'installed': withPlugin
                ? [
                    plugin(
                      'mdblist-catalog',
                      'catalog',
                      'MDBList Catalogs',
                      icon: 'list_alt_outlined',
                    ),
                    plugin(
                      'simkl-catalog',
                      'catalog',
                      'Simkl Catalogs',
                      icon: 'grid_view_outlined',
                    ),
                    plugin(
                      'tvdb-catalog',
                      'catalog',
                      'TheTVDB Catalogs',
                      icon: 'live_tv_outlined',
                    ),
                  ]
                : <Map<String, dynamic>>[],
          },
          {
            'id': 'skin',
            'label': 'Skins',
            'description': 'Appearance',
            'exclusive': true,
            'active_plugin_id': null,
            'installed': <Map<String, dynamic>>[],
          },
        ],
      };
    } else if (path.contains('/directory/')) {
      payload = {
        'source': 'tmdb',
        'directory_id': 'curated',
        'entries': [
          {
            'id': '97710',
            'title': 'A24',
            'subtitle': 'vancityguy · 181 items',
            'media_types': ['movie', 'show'],
            'params': {'list_id': 97710},
            'item_count': 181,
          },
          {
            'id': '121077',
            'title': 'Psychological Thrillers',
            'subtitle': 'w2dwave · 199 items',
            'media_types': ['movie', 'show'],
            'params': {'list_id': 121077},
            'item_count': 199,
          },
        ],
        'count': 2,
        'page': 1,
        'has_more': false,
        'total': 2,
      };
    } else if (path.startsWith('/api/v1/catalog/')) {
      payload = {
        'category': 'x',
        'media_type': 'movie',
        'items': [],
        'count': 0,
        'has_more': false,
      };
    }

    return ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

String? _focusLabel() => FocusManager.instance.primaryFocus?.debugLabel;

void main() {
  late ProviderContainer container;
  late _FakeAdapter adapter;

  Future<void> pumpSettings(
    WidgetTester tester, {
    int widgetCount = 6,
    bool withPlugin = false,
    UiDensity density = UiDensity.desktop,
  }) async {
    final client = ApiClient('http://test.local');
    adapter = _FakeAdapter(widgetCount: widgetCount, withPlugin: withPlugin);
    client.dio.httpClientAdapter = adapter;

    container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(client),
        // The device this ships to is always TV density, and that branch takes
        // different code in the focus surface and the app-level dpad theme.
        uiDensityProvider.overrideWith(() => UiDensityNotifier(density)),
      ],
    );
    addTearDown(container.dispose);

    await tester.binding.setSurfaceSize(const Size(1600, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const WarpApp()),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Navigate to Settings the way the app does, then let its futures resolve.
    final settingsTab = find.text('Settings');
    expect(settingsTab, findsWidgets, reason: 'Settings tab must exist');
    await tester.tap(settingsTab.first, warnIfMissed: false);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    // One pump = one frame. Deliberately NOT pumpAndSettle: the bug class here
    // is focus work needing a frame nobody scheduled, and settling hides it.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Focus a settings control by its pool key, the way the page itself would.
  ///
  /// Goes through the real widget tree rather than the pool, so a key that the
  /// panel never rendered fails here instead of silently focusing a detached
  /// node.
  bool focusByLabel(String key) {
    FocusNode? found;
    void visit(FocusNode node) {
      if (node.debugLabel == 'Settings/$key') found ??= node;
      for (final child in node.children) {
        visit(child);
      }
    }

    visit(FocusManager.instance.rootScope);
    found?.requestFocus();
    return found != null;
  }

  /// Select a sidebar section, the way pressing Select on it does.
  ///
  /// Focusing the entry is not enough: the sidebar always renders every
  /// section, but only the *selected* one's content is built — and the content
  /// nodes are what traversal into the panel resolves against.
  Future<void> openSection(WidgetTester tester, String id) async {
    expect(
      focusByLabel('sidebar:$id'),
      isTrue,
      reason: 'the $id sidebar entry must be rendered',
    );
    await tester.pump();
    await press(tester, LogicalKeyboardKey.enter);
  }

  testWidgets('sidebar reaches the Catalog section and enters it', (
    tester,
  ) async {
    await pumpSettings(tester);
    await openSection(tester, 'catalog');

    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(
      _focusLabel(),
      'Settings/catalog:movies',
      reason: 'Right from the sidebar enters the panel at its first control',
    );
  });

  testWidgets('sidebar reaches Subtitles language options', (tester) async {
    await pumpSettings(tester);
    await openSection(tester, 'subtitles');

    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(
      _focusLabel(),
      'Settings/subtitles:language:eng',
      reason:
          'Right from the sidebar enters the first subtitle language option',
    );

    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusLabel(), 'Settings/subtitles:language:fra');
  });

  testWidgets('Down walks every configured catalog row', (tester) async {
    await pumpSettings(tester, widgetCount: 6);
    await openSection(tester, 'catalog');

    expect(focusByLabel('catalog:movies'), isTrue);
    await tester.pump();

    // Toggle row -> the first *configurable* row. Row 0 is the pinned
    // Continue Watching row: it has no controls, so the D-pad steps over it.
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(
      _focusLabel(),
      'Settings/catalog:configure:1',
      reason: 'Down from the media toggle must skip the pinned row',
    );

    // Then one row per configurable widget.
    for (var i = 2; i < 6; i++) {
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(
        _focusLabel(),
        'Settings/catalog:configure:$i',
        reason: 'Down from row ${i - 1} must reach row $i',
      );
    }

    // Past the last row: Add Row, then the Save/Refresh action row.
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusLabel(), 'Settings/catalog:addRow');

    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusLabel(), 'Settings/catalog:save');

    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusLabel(), 'Settings/catalog:refresh');
  });

  testWidgets('a row exposes Remove to its right', (tester) async {
    await pumpSettings(tester, widgetCount: 6);
    await openSection(tester, 'catalog');

    expect(focusByLabel('catalog:configure:2'), isTrue);
    await tester.pump();

    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(
      _focusLabel(),
      'Settings/catalog:remove:2',
      reason: 'Right from Configure reaches that row\'s Remove control',
    );

    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(_focusLabel(), 'Settings/catalog:configure:2');
  });

  testWidgets('Add Row extends the traversal grid', (tester) async {
    await pumpSettings(tester, widgetCount: 6);
    await openSection(tester, 'catalog');

    expect(focusByLabel('catalog:addRow'), isTrue);
    await tester.pump();

    await press(tester, LogicalKeyboardKey.enter);

    // The new row must be reachable — this is the assertion that would fail if
    // `_catalogRows` and the widget tree disagreed about the row count.
    expect(focusByLabel('catalog:configure:6'), isTrue);
    await tester.pump();

    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(
      _focusLabel(),
      'Settings/catalog:addRow',
      reason: 'the seventh row is still below the cap, so Add Row remains',
    );
  });

  testWidgets('Remove leaves focus on a live node', (tester) async {
    await pumpSettings(tester, widgetCount: 6);
    await openSection(tester, 'catalog');

    expect(focusByLabel('catalog:remove:5'), isTrue);
    await tester.pump();

    await press(tester, LogicalKeyboardKey.enter);

    // The removed row's nodes get reaped; focus must have moved somewhere real.
    final label = _focusLabel();
    expect(label, isNotNull);
    expect(
      label,
      anyOf('Settings/catalog:configure:4', 'Settings/catalog:save'),
      reason: 'focus must land on a row that still exists',
    );
    expect(
      FocusManager.instance.primaryFocus?.context,
      isNotNull,
      reason: 'the focused node must still be mounted',
    );
  });

  testWidgets('the pinned Continue Watching row exposes no controls', (
    tester,
  ) async {
    await pumpSettings(tester, widgetCount: 6);
    await openSection(tester, 'catalog');

    expect(
      focusByLabel('catalog:configure:0'),
      isFalse,
      reason: 'the pinned row must have no Configure control',
    );
    expect(
      focusByLabel('catalog:remove:0'),
      isFalse,
      reason: 'the pinned row must have no Remove control',
    );
    // ...and it is still on screen, just not actionable.
    expect(find.text('Continue Watching'), findsWidgets);
  });

  testWidgets('saved row titles render without needing a Save first', (
    tester,
  ) async {
    await pumpSettings(tester, widgetCount: 6);
    await openSection(tester, 'catalog');

    // The server's rows are `List 1..5`; the built-in defaults are named
    // differently ("Trending Today" etc). Seeing the server's names means the
    // draft was adopted in the frame the config arrived, not a frame later.
    expect(
      find.text('List 1'),
      findsOneWidget,
      reason: 'the panel must show the saved configuration immediately',
    );
    expect(find.text('Trending Today'), findsNothing);
  });

  /// Open the picker on a configurable row and land on its card grid.
  Future<void> openPicker(WidgetTester tester) async {
    expect(focusByLabel('catalog:configure:1'), isTrue);
    await tester.pump();
    await press(tester, LogicalKeyboardKey.enter);
  }

  testWidgets('the focused Movies tab shows a ring against its own fill', (
    tester,
  ) async {
    await pumpSettings(tester, widgetCount: 6);
    await openSection(tester, 'catalog');

    // Arrive on the pre-selected Movies tab the way Right-from-sidebar does.
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusLabel(), 'Settings/catalog:movies');

    // Find the decorated surface behind the focused tab's label.
    final decorated = tester
        .widgetList<Container>(
          find.ancestor(
            of: find.text('Movies'),
            matching: find.byType(Container),
          ),
        )
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .where((d) => d.border != null)
        .toList();
    expect(decorated, isNotEmpty, reason: 'the tab must draw a border');

    final decoration = decorated.first;
    final ring = (decoration.border as Border).top.color;
    final fill = decoration.color;

    // The whole bug: the selected tab's fill is the accent colour, and the
    // ring defaulted to that same accent — drawn, but invisible. A ring the
    // same colour as what it sits on is not a focus indicator.
    expect(
      ring,
      isNot(equals(fill)),
      reason: 'the focus ring must contrast with the fill underneath it',
    );
  });

  testWidgets('a directory def opens a second modal instead of closing', (
    tester,
  ) async {
    await pumpSettings(tester, widgetCount: 6);
    await openSection(tester, 'catalog');
    await openPicker(tester);

    expect(find.text('Curated Lists'), findsWidgets);
    await tester.tap(find.text('Curated Lists').first, warnIfMissed: false);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // The nested modal is up, listing entries...
    expect(
      find.text('A24'),
      findsOneWidget,
      reason: 'the directory browser must list the source\'s entries',
    );
    // ...and the outer picker is still mounted underneath, not popped.
    expect(
      find.text('TMDb'),
      findsWidgets,
      reason: 'the outer picker stays open beneath the directory browser',
    );
  });

  testWidgets('D-pad walks the directory entries', (tester) async {
    await pumpSettings(tester, widgetCount: 6);
    await openSection(tester, 'catalog');
    await openPicker(tester);

    await tester.tap(find.text('Curated Lists').first, warnIfMissed: false);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Autofocus lands on the first entry; Down reaches the second.
    expect(_focusLabel(), 'CatalogDirectoryEntry-0');
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusLabel(), 'CatalogDirectoryEntry-1');
    // Past the last entry sits the close button — no `has_more`, so no
    // Load More row in the grid.
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusLabel(), 'CatalogDirectoryClose');
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(_focusLabel(), 'CatalogDirectoryEntry-1');
  });

  testWidgets('picking a directory entry writes its params into the row', (
    tester,
  ) async {
    await pumpSettings(tester, widgetCount: 6);
    await openSection(tester, 'catalog');
    await openPicker(tester);

    await tester.tap(find.text('Curated Lists').first, warnIfMissed: false);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('A24'), warnIfMissed: false);
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Both modals are gone and the row carries the *entry's* name, not the
    // bucket's — proof the selection travelled back out through both layers.
    expect(find.text('A24'), findsOneWidget);
    expect(find.text('Curated Lists'), findsNothing);
  });

  testWidgets('the picker does not offer the pinned My Library source', (
    tester,
  ) async {
    await pumpSettings(tester, widgetCount: 6);
    await openSection(tester, 'catalog');

    // Open the picker on a configurable row.
    expect(focusByLabel('catalog:configure:1'), isTrue);
    await tester.pump();
    await press(tester, LogicalKeyboardKey.enter);

    expect(
      find.text('TMDb'),
      findsWidgets,
      reason: 'the picker should be open with its source tabs',
    );
    expect(
      find.text('My Library'),
      findsNothing,
      reason:
          'Continue Watching is pinned as row 1, so its source has nothing '
          'selectable to offer',
    );
  });

  testWidgets('sidebar labels every plugin as <service>-<kind>', (
    tester,
  ) async {
    await pumpSettings(tester, withPlugin: true);

    // A catalog plugin reads as "<service>-Catalogs", hyphenated, with the
    // plugin's own trailing "Catalogs" collapsed rather than repeated.
    expect(find.text('Simkl-Catalogs'), findsOneWidget);
    expect(find.text('TheTVDB-Catalogs'), findsOneWidget);
    expect(find.text('Simkl Catalogs'), findsNothing);
    expect(find.text('TheTVDB Catalogs'), findsNothing);

    // The same service's tracker stays distinguishable beside its catalog.
    expect(find.text('Simkl-Tracker'), findsOneWidget);
  });

  testWidgets('an installed catalog plugin gets its own sidebar section', (
    tester,
  ) async {
    await pumpSettings(tester, withPlugin: true);

    expect(
      focusByLabel('sidebar:plugin:simkl-catalog'),
      isTrue,
      reason:
          'a catalog plugin declaring settings must appear in the sidebar '
          'with no client-side change',
    );
  });

  // ── Plugins panel ───────────────────────────────────────────────────────
  //
  // Disable and Remove are the two controls that can leave a user stuck with a
  // plugin they cannot get rid of, and neither shows anything on screen when it
  // silently does nothing. Asserting the HTTP call was issued is the only check
  // that distinguishes "did not fire" from "fired and the row looks the same".

  testWidgets('Select on a plugin toggle issues the disable call', (
    tester,
  ) async {
    await pumpSettings(tester, withPlugin: true);
    await openSection(tester, 'plugins');

    expect(
      focusByLabel('plugins:catalog:row:simkl-catalog'),
      isTrue,
      reason: 'the enable/disable toggle must be rendered and focusable',
    );
    await tester.pump();

    await press(tester, LogicalKeyboardKey.enter);

    expect(
      adapter.requests,
      contains('POST /api/v1/plugins/simkl-catalog/disable'),
      reason: 'Select on an enabled plugin toggle must disable it',
    );
  });

  testWidgets('Select on a plugin toggle issues the disable call (TV)', (
    tester,
  ) async {
    await pumpSettings(tester, withPlugin: true, density: UiDensity.tv);
    await openSection(tester, 'plugins');

    expect(focusByLabel('plugins:catalog:row:simkl-catalog'), isTrue);
    await tester.pump();

    await press(tester, LogicalKeyboardKey.enter);

    expect(
      adapter.requests,
      contains('POST /api/v1/plugins/simkl-catalog/disable'),
      reason: 'the toggle must work at the density the device actually runs',
    );
  });

  testWidgets('the panel keeps focus while a toggle is in flight', (
    tester,
  ) async {
    await pumpSettings(tester, withPlugin: true);
    adapter.mutationDelay = const Duration(milliseconds: 400);
    await openSection(tester, 'plugins');

    expect(focusByLabel('plugins:catalog:row:simkl-catalog'), isTrue);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Mid-flight: the row swaps its controls for a spinner. If that takes the
    // focused node with it, the remote is dead from here on — every later
    // press goes nowhere, which reads as "the button does nothing".
    expect(
      _focusLabel(),
      isNotNull,
      reason: 'a pending toggle must not leave the page with nothing focused',
    );

    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(
      _focusLabel(),
      startsWith('Settings/plugins:'),
      reason: 'once the toggle settles, focus must be back on a live control',
    );
  });

  testWidgets('Select on Remove issues the uninstall call', (tester) async {
    await pumpSettings(tester, withPlugin: true);
    await openSection(tester, 'plugins');

    expect(
      focusByLabel('plugins:catalog:remove:simkl-catalog'),
      isTrue,
      reason: 'the Remove control must be rendered and focusable',
    );
    await tester.pump();

    await press(tester, LogicalKeyboardKey.enter);

    // The confirmation is the point of the control, so it must be reachable
    // with the remote — not merely present in the tree.
    expect(
      find.text('Remove Simkl Catalogs?'),
      findsOneWidget,
      reason: 'Select on Remove must open the confirmation',
    );

    // A Material AlertDialog leaves primaryFocus null here: Select does
    // nothing, and once it closes the panel behind it is dead too. The
    // confirmation must own focus.
    expect(
      _focusLabel(),
      'WarpConfirm/cancel',
      reason: 'the confirmation must take focus, defaulting to the safe answer',
    );

    // Right to Remove, then Select.
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusLabel(), 'WarpConfirm/confirm');

    await press(tester, LogicalKeyboardKey.enter);

    expect(
      adapter.requests.where((r) => r.startsWith('DELETE /api/v1/plugins/')),
      isNotEmpty,
      reason: 'confirming must issue the uninstall',
    );
  });

  testWidgets('the remote can walk from the sidebar to every plugin control', (
    tester,
  ) async {
    // No focusByLabel here on purpose. Jumping straight to a node proves the
    // node exists; it does not prove the remote can get to it, which is the
    // only thing that matters when the complaint is "the button does nothing".
    await pumpSettings(tester, withPlugin: true, density: UiDensity.tv);
    await openSection(tester, 'plugins');

    await press(tester, LogicalKeyboardKey.arrowRight);
    final visited = <String>{if (_focusLabel() != null) _focusLabel()!};

    // Walk the panel the way a user does: Down the left column, and Right onto
    // the sibling toggle wherever a row has one. The Install rows are a single
    // control, so Right there leaves the panel by design — nothing to probe.
    for (var i = 0; i < 24; i++) {
      final here = _focusLabel();
      if (here != null && here.contains(':remove:')) {
        await press(tester, LogicalKeyboardKey.arrowRight);
        final right = _focusLabel();
        if (right != null) visited.add(right);
        await press(tester, LogicalKeyboardKey.arrowLeft);
      }
      await press(tester, LogicalKeyboardKey.arrowDown);
      final down = _focusLabel();
      if (down != null) visited.add(down);
    }

    const expected = {
      'tracker': ['simkl-tracker'],
      'catalog': ['mdblist-catalog', 'simkl-catalog', 'tvdb-catalog'],
    };
    for (final entry in expected.entries) {
      for (final plugin in entry.value) {
        expect(
          visited,
          contains('Settings/plugins:${entry.key}:row:$plugin'),
          reason: 'the enable/disable toggle for $plugin must be reachable',
        );
        expect(
          visited,
          contains('Settings/plugins:${entry.key}:remove:$plugin'),
          reason: 'the Remove control for $plugin must be reachable',
        );
      }
    }
  });

  testWidgets('backing out of Remove leaves the panel usable', (tester) async {
    // The reported sequence, end to end. Cancelling a confirmation used to
    // leave primaryFocus null, which killed the *toggle* as well — one broken
    // dialog is enough to make every other control on the panel look broken.
    await pumpSettings(tester, withPlugin: true, density: UiDensity.tv);
    await openSection(tester, 'plugins');

    expect(focusByLabel('plugins:catalog:remove:simkl-catalog'), isTrue);
    await tester.pump();
    await press(tester, LogicalKeyboardKey.enter);
    expect(find.text('Remove Simkl Catalogs?'), findsOneWidget);

    await press(tester, LogicalKeyboardKey.escape);
    expect(find.text('Remove Simkl Catalogs?'), findsNothing);
    expect(
      adapter.requests.where((r) => r.startsWith('DELETE /api/v1/plugins/')),
      isEmpty,
      reason: 'backing out must not uninstall anything',
    );

    expect(
      _focusLabel(),
      startsWith('Settings/plugins:'),
      reason: 'focus must come back to the panel, not vanish',
    );

    // And the toggle still works — the symptom that sent us looking here.
    expect(focusByLabel('plugins:catalog:row:simkl-catalog'), isTrue);
    await tester.pump();
    await press(tester, LogicalKeyboardKey.enter);
    expect(
      adapter.requests,
      contains('POST /api/v1/plugins/simkl-catalog/disable'),
    );
  });
}
