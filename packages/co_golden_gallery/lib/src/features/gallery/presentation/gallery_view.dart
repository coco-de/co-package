// Internal gallery feature types.
// ignore_for_file: public_member_api_docs

import 'package:coui_web/coui_web.dart';

import '../../../model.dart';
import '../../../version_comparison.dart';
import '../application/gallery_cubit.dart';
import '../data/gallery_page_data.dart';

class GalleryView extends StatefulComponent {
  GalleryView({
    required this.data,
    required this.filters,
    required this.cubit,
    required this.onOpen,
    required this.onTheme,
    super.key,
  });

  final GalleryPageData data;
  final GalleryFilters filters;
  final GalleryCubit cubit;
  final void Function(int) onOpen;
  final void Function(CoreThemeMode) onTheme;

  GalleryCatalog get catalog => data.catalog;
  late final _layoutFilters = (
    filters.query,
    filters.axes,
    filters.failedOnly,
    filters.changedOnly,
    filters.baseline,
  );
  late final _baseline = catalog.baselines
      .where((baseline) => baseline.label == filters.baseline)
      .firstOrNull;

  /// Variants only the selected version has. They are not captures of this
  /// run, so the capture and design filters hide them.
  late final _removed = <(GalleryScenario, List<GalleryImage>)>[
    if (!filters.failedOnly)
      for (final scenario in _baseline?.removed ?? const <GalleryScenario>[])
        if (matchesScenario(filters, scenario))
          if ([
                for (final image in scenario.images)
                  if (matchesVariant(filters, image)) image,
              ]
              case final images when images.isNotEmpty)
            (scenario, images),
  ];
  late final _scenarios = [
    for (final scenario in catalog.scenarios)
      if (matchesScenario(filters, scenario) && scenario.images.any(_inLayout))
        scenario,
  ];
  late final _visibleCount = _scenarios
      .expand((scenario) => scenario.images)
      .where(_isVisible)
      .length;

  bool _inLayout(GalleryImage image) =>
      matchesVariant(filters, image) &&
      matchesStatus(filters, image, includeDesign: false);

  bool _isVisible(GalleryImage image) =>
      matchesVariant(filters, image) && matchesStatus(filters, image);

  late final _designScenarios = {
    for (final scenario in _scenarios)
      if (scenario.images.any(
        (image) => _inLayout(image) && _hasDesignDifference(image),
      ))
        scenario,
  };

  List<int> get visiblePreviews => [
    for (final scenario in [
      for (final suite in _matrixSuites) ..._matrixOf(suite),
      ..._plain,
    ])
      for (final image
          in scenario.fromManifest
              ? _matrixLayout(scenario).images
              : scenario.images)
        if (data.imageIndices[image] case final index? when _isVisible(image))
          index,
    if (!filters.designOnly)
      for (final (_, images) in _removed)
        for (final image in images) ?data.imageIndices[image],
  ];

  List<GalleryScenario> get _plain => [
    for (final scenario in _scenarios)
      if (!scenario.fromManifest) scenario,
  ];

  List<String> get _matrixSuites => [
    for (final suite in catalog.suites)
      if (_scenarios.any(
        (scenario) => scenario.suite == suite && scenario.fromManifest,
      ))
        suite,
  ];

  Iterable<GalleryScenario> _matrixOf(String suite) => _scenarios.where(
    (scenario) => scenario.suite == suite && scenario.fromManifest,
  );

  @override
  State<GalleryView> createState() => _GalleryViewState();

  Component _layout() => _e('div', classes: 'layout', [_toc(), _main()]);

  Component _header() {
    final generated = data.generatedAt.toIso8601String().substring(0, 16);
    return _e('header', classes: 'top', [
      _e('div', classes: 'title', [
        _e('h1', [_t(data.title)]),
        _e('ul', classes: 'stats', [
          _stat(catalog.scenarios.length, '시나리오'),
          _stat(catalog.imageCount, '이미지'),
          _stat(
            catalog.failedCount,
            '실패',
            status: catalog.failedCount > 0 ? 'bad' : 'good',
          ),
          if (catalog.designComparisonCount > 0)
            _stat(catalog.designDifferenceCount, '디자인 차이'),
          if (_baseline case final baseline?)
            _stat(
              catalog.versionChangeCount(baseline),
              '${baseline.label} 이후 변경',
            ),
        ]),
        _e('dl', classes: 'meta', [
          if (catalog.baselines.isNotEmpty)
            _e('div', [
              _e('dt', [_t('버전')]),
              _e('dd', [
                _t(
                  '${catalog.baselines.map((baseline) => baseline.label).join(', ')} → '
                  '${data.currentVersion ?? '현재'}',
                ),
              ]),
            ]),
          for (final (label, value) in data.metadata)
            _e('div', [
              _e('dt', [_t(label)]),
              _e('dd', [_t(value)]),
            ]),
          _e('div', [
            _e('dt', [_t('생성')]),
            _e('dd', [_t('$generated UTC')]),
          ]),
        ]),
      ]),
      _e('div', classes: 'actions', [
        for (final (label, url) in data.links)
          Button(
            href: url,
            external: true,
            variant: CoreButtonVariant.outline,
            size: CoreComponentSize.sm,
            child: _t(label),
          ),
        Button(
          id: 'theme-toggle',
          variant: CoreButtonVariant.outline,
          size: CoreComponentSize.sm,
          attributes: const {'aria-label': '화면 테마 전환'},
          onPressed: () => onTheme(switch (filters.theme) {
            CoreThemeMode.dark => CoreThemeMode.light,
            CoreThemeMode.light => CoreThemeMode.system,
            CoreThemeMode.system => CoreThemeMode.dark,
          }),
          child: _t(switch (filters.theme) {
            CoreThemeMode.dark => '테마: 어둡게',
            CoreThemeMode.light => '테마: 밝게',
            CoreThemeMode.system => '테마: 자동',
          }),
        ),
      ]),
    ]);
  }

  Component _stat(int count, String label, {String? status}) =>
      _e('li', classes: status, [
        _e('b', [_t('$count')]),
        _t(' $label'),
      ]);

  Component _toolbar() {
    final images = [
      for (final scenario in catalog.scenarios) ...scenario.images,
    ];
    List<String> distinct(String? Function(GalleryImage image) pick) {
      final seen = <String>{};
      return [
        for (final image in images)
          if (pick(image) case final value? when seen.add(value)) value,
      ];
    }

    return _e(
      'div',
      classes: 'toolbar',
      attributes: const {'role': 'search'},
      [
        _e('div', classes: 'search-field', [
          TextField(
            id: 'q',
            label: '검색',
            type: CoreInputType.search,
            variant: CoreTextFieldVariant.filled,
            size: CoreComponentSize.sm,
            placeholder: const Text('시나리오, 설명, 파일 이름'),
            value: filters.query,
            onChanged: (query) => cubit.update(query: query),
          ),
        ]),
        _select(GalleryAxis.suite, '스위트', catalog.suites),
        _select(GalleryAxis.device, '기기', distinct((image) => image.device)),
        _select(GalleryAxis.theme, '테마', distinct((image) => image.theme)),
        _select(GalleryAxis.locale, '언어', distinct((image) => image.locale)),
        Checkbox(
          id: 'f-failed',
          size: CoreComponentSize.sm,
          label: '실패만',
          checkboxStyle: const CoreCheckboxStyle(
            boxBorderColor: CoreColor.token(CoreColors.outline),
          ),
          checked: filters.failedOnly,
          onChanged: (value) => cubit.update(failedOnly: value),
        ),
        Checkbox(
          id: 'f-design',
          size: CoreComponentSize.sm,
          label: '디자인 차이만',
          checkboxStyle: const CoreCheckboxStyle(
            boxBorderColor: CoreColor.token(CoreColors.outline),
          ),
          checked: filters.designOnly,
          onChanged: (value) => cubit.update(designOnly: value),
        ),
        if (catalog.baselines.isNotEmpty) ...[
          Select<String>(
            id: 'f-baseline',
            classes: 'gallery-select',
            label: '비교 버전',
            value: filters.baseline!,
            size: CoreSelectSize.sm,
            variant: CoreSelectVariant.filled,
            items: [
              for (final baseline in catalog.baselines)
                CoreSelectItem(value: baseline.label, label: baseline.label),
            ],
            onChanged: (value) => cubit.update(baseline: value),
          ),
          Checkbox(
            id: 'f-changed',
            size: CoreComponentSize.sm,
            label: '버전 변경만',
            checkboxStyle: const CoreCheckboxStyle(
              boxBorderColor: CoreColor.token(CoreColors.outline),
            ),
            checked: filters.changedOnly,
            onChanged: (value) => cubit.update(changedOnly: value),
          ),
        ],
        _e(
          'output',
          id: 'visible',
          attributes: const {'aria-live': 'polite'},
          [_t('$_visibleCount / ${catalog.imageCount} 표시')],
        ),
      ],
    );
  }

  Component _select(GalleryAxis axis, String label, List<String> values) =>
      Select<String>(
        id: 'f-${axis.name}',
        classes: 'gallery-select',
        label: label,
        value: filters.axes[axis] ?? '',
        size: CoreSelectSize.sm,
        variant: CoreSelectVariant.filled,
        items: [
          const CoreSelectItem(value: '', label: '전체'),
          for (final value in values)
            CoreSelectItem(value: value, label: value),
        ],
        onChanged: (value) => cubit.update(axis: axis, value: value),
      );

  Component _toc() => _e(
    'nav',
    classes: 'toc',
    attributes: const {'aria-label': '시나리오 목록'},
    [
      _disclosure(_t('시나리오'), [
        for (final suite in _matrixSuites)
          _e(
            'div',
            classes: 'toc-suite',
            key: ValueKey('suite:$suite'),
            attributes: {
              'data-suite': suite,
              'data-design-match':
                  '${_matrixOf(suite).any(_designScenarios.contains)}',
            },
            [
              _e('h2', [_t(suite)]),
              _e('ul', [
                for (final scenario in _matrixOf(suite))
                  _tocItem(scenario, scenario.name),
              ]),
            ],
          ),
        if (_plain.isNotEmpty)
          _e(
            'div',
            classes: 'toc-suite plain',
            key: const ValueKey('plain'),
            attributes: {
              'data-design-match': '${_plain.any(_designScenarios.contains)}',
            },
            [
              _e('h2', [_t(data.plainTitle)]),
              _e('ul', [
                for (final scenario in _plain)
                  _tocItem(scenario, _plainHeading(scenario)),
              ]),
            ],
          ),
      ], expanded: true),
    ],
  );

  Component _tocItem(GalleryScenario scenario, String label) => _e(
    'li',
    key: ValueKey(scenario.anchor),
    attributes: {
      'data-toc': scenario.anchor,
      'data-design-match': '${_designScenarios.contains(scenario)}',
    },
    [
      Link(
        href: '#${scenario.anchor}',
        underline: false,
        classes: 'toc-link',
        child: _t(label),
      ),
      _e('span', classes: 'count', [_t('${scenario.images.length}')]),
      if (scenario.failedCount > 0)
        _e('span', classes: 'count fail', [_t('실패 ${scenario.failedCount}')]),
    ],
  );

  Component _main() => _e('main', id: 'gallery', [
    for (final suite in _matrixSuites)
      _e(
        'section',
        classes: 'suite',
        key: ValueKey('suite:$suite'),
        attributes: {
          'data-suite': suite,
          'data-design-match':
              '${_matrixOf(suite).any(_designScenarios.contains)}',
        },
        [
          _e('h2', classes: 'suite-title', [_t(suite)]),
          for (final scenario in _matrixOf(suite))
            _scenario(scenario, scenario.name),
        ],
      ),
    if (_plain.isNotEmpty)
      _e(
        'section',
        classes: 'suite plain',
        key: const ValueKey('plain'),
        attributes: {
          'data-design-match': '${_plain.any(_designScenarios.contains)}',
        },
        [
          _e('h2', classes: 'suite-title', [_t(data.plainTitle)]),
          _e('p', classes: 'suite-note', [
            _t('기기·테마·언어 정보가 없는 이미지입니다. 기기·테마·언어 필터를 고르면 숨겨집니다.'),
          ]),
          for (final scenario in _plain)
            _scenario(scenario, _plainHeading(scenario)),
        ],
      ),
    if (_removed.isNotEmpty)
      _e(
        'section',
        id: 'removed',
        classes: 'suite removed',
        key: const ValueKey('removed'),
        attributes: const {'data-design-match': 'false'},
        [
          _e('h2', classes: 'suite-title', [_t('${filters.baseline}에만 있는 화면')]),
          _e('p', classes: 'suite-note', [
            _t('현재 버전에서 캡처되지 않은 화면입니다. 이미지 수에는 포함하지 않습니다.'),
          ]),
          for (final (scenario, images) in _removed)
            _e(
              'section',
              id: 'removed--${scenario.anchor}',
              classes: 'scenario',
              key: ValueKey('removed--${scenario.anchor}'),
              attributes: const {'data-design-match': 'false'},
              [
                _e('div', classes: 'scenario-content', [
                  _e('h3', [_t(_plainHeading(scenario))]),
                  _e('div', classes: 'cards', [
                    for (final image in images)
                      _e(
                        'figure',
                        classes: 'card',
                        attributes: _imageAttributes(image, null),
                        [
                          _shot(scenario, image),
                          _e('figcaption', [_t(image.label)]),
                        ],
                      ),
                  ]),
                ]),
              ],
            ),
        ],
      ),
    EmptyState.compact(
      id: 'empty',
      title: const Text('조건에 맞는 이미지가 없습니다.'),
      showIcon: false,
    ),
  ]);

  Component _scenario(GalleryScenario scenario, String heading) {
    return _e(
      'section',
      id: scenario.anchor,
      classes: 'scenario',
      key: ValueKey(scenario.anchor),
      attributes: {
        'data-suite': scenario.suite,
        'data-design-match': '${_designScenarios.contains(scenario)}',
      },
      [
        Card(
          classes: 'scenario-card',
          cardStyle: const CoreCardStyle(
            sizing: CoreCardSizing.expand,
            elevation: CoreCardElevation.none,
            borderRadius: CoreBorderRadius.all(CoreRadius.radius6),
            padding: CoreEdgeInsets.all(20),
          ),
          child: _e('div', classes: 'scenario-content', [
            _e('div', classes: 'scenario-head', [
              _e('h3', [_t(heading)]),
              if (scenario.description case final description?)
                _e('p', [_t(description)]),
              _e('div', classes: 'badges', [
                Badge(
                  variant: CoreBadgeVariant.outlined,
                  child: _t(
                    '${scenario.fromManifest ? '매트릭스' : '이미지'} ${scenario.images.length}',
                  ),
                ),
                if (scenario.failedCount > 0)
                  Badge(
                    tone: CoreBadgeTone.destructive,
                    variant: CoreBadgeVariant.filled,
                    child: _t('실패 ${scenario.failedCount}'),
                  ),
              ]),
            ]),
            if (scenario.fromManifest) _matrix(scenario) else _cards(scenario),
          ]),
        ),
      ],
    );
  }

  _MatrixLayout _matrixLayout(GalleryScenario scenario) {
    final images = scenario.images;
    final axes = scenario.axes;
    final cells = <String, GalleryImage>{};
    final samples = <String, GalleryImage>{};
    for (final image in images) {
      cells['${image.device ?? image.name}\u0000${image.columnKey}'] = image;
      samples.putIfAbsent(image.columnKey, () => image);
    }
    final devices = _sorted(
      _firstSeen([for (final image in images) image.device ?? image.name]),
      [_rank(_orderOf(axes?.devices, const []))],
      (device) => [device],
    );
    final themeRank = _rank(
      _orderOf(axes?.themes, [for (final image in images) image.theme ?? '']),
    );
    final localeRank = _rank(
      _orderOf(axes?.locales, [for (final image in images) image.locale ?? '']),
    );
    final scaleRank = _rank(
      _orderOf(axes?.textScales, [
        for (final image in images) image.textScale ?? 1.0,
      ]),
    );
    final columns = _sorted<String, Object>(
      samples.keys.toList(),
      [
        (value) => themeRank(value),
        (value) => localeRank(value),
        (value) => scaleRank(value),
      ],
      (column) {
        final image = samples[column]!;
        return [image.theme ?? '', image.locale ?? '', image.textScale ?? 1.0];
      },
    );

    return _MatrixLayout(
      devices: devices
          .where((device) => matchesAxis(filters, GalleryAxis.device, device))
          .toList(),
      columns: columns
          .where(
            (column) =>
                matchesAxis(
                  filters,
                  GalleryAxis.theme,
                  samples[column]!.theme,
                ) &&
                matchesAxis(
                  filters,
                  GalleryAxis.locale,
                  samples[column]!.locale,
                ),
          )
          .toList(),
      cells: cells,
      samples: samples,
    );
  }

  Component _matrix(GalleryScenario scenario) {
    final layout = _matrixLayout(scenario);
    final _MatrixLayout(:devices, :columns, :cells, :samples) = layout;
    return _e('div', classes: 'matrix-wrap', [
      Table(
        classes: 'matrix',
        attributes: const {'role': 'table', 'aria-label': '기기별 캡처'},
        defaultColumnWidth: const CoreIntrinsicTableSize(),
        clipBehavior: CoreClipMode.none,
        tableStyle: const CoreTableStyle(
          headerPadding: CoreEdgeInsets.all(12),
          cellPadding: CoreEdgeInsets.all(12),
        ),
        rows: [
          CoreTableRowData<Component>.header(
            cells: [
              const CoreTableCellData(child: Text('기기')),
              for (final column in columns)
                CoreTableCellData(
                  child: _e(
                    'span',
                    attributes: {
                      'data-variant-theme': samples[column]?.theme ?? '',
                      'data-locale': samples[column]?.locale ?? '',
                    },
                    [_t(column)],
                  ),
                ),
            ],
          ),
          for (final device in devices)
            CoreTableRowData<Component>(
              cells: [
                CoreTableCellData(
                  child: _e(
                    'span',
                    attributes: {'data-row-device': device},
                    [_t(device)],
                  ),
                ),
                for (final column in columns)
                  if (cells['$device\u0000$column'] case final image?)
                    CoreTableCellData(
                      child: _e(
                        'div',
                        classes:
                            matchesStatus(filters, image, includeDesign: false)
                            ? null
                            : 'muted',
                        attributes: _imageAttributes(image, filters.baseline),
                        [_shot(scenario, image)],
                      ),
                    )
                  else
                    const CoreTableCellData(child: Text('—')),
              ],
            ),
        ],
      ),
    ]);
  }

  Component _cards(GalleryScenario scenario) => _e('div', classes: 'cards', [
    for (final image in scenario.images.where(_inLayout))
      _e(
        'figure',
        classes: 'card',
        attributes: _imageAttributes(image, filters.baseline),
        [
          _shot(scenario, image),
          _e('figcaption', [_t(image.name)]),
        ],
      ),
  ]);

  Component _shot(GalleryScenario scenario, GalleryImage image) {
    final failed = image.status == GalleryStatus.failed;
    final flags = <Component>[
      if (image.designComparison case final design?)
        Badge(
          variant: CoreBadgeVariant.outlined,
          tone: switch (design.designStatus) {
            'fail' ||
            'different' ||
            'sizeMismatch' => CoreBadgeTone.destructive,
            'undetermined' => CoreBadgeTone.warning,
            _ => CoreBadgeTone.success,
          },
          classes: 'design-flag',
          attributes: {'data-design-status': design.designStatus},
          child: _t(design.flag),
        ),
      if (image.versions[filters.baseline] case final version?
          when version.hasChange)
        Badge(
          variant: CoreBadgeVariant.outlined,
          tone: version.designTrend == GalleryDesignTrend.regressed
              ? CoreBadgeTone.destructive
              : CoreBadgeTone.warning,
          classes: 'version-flag',
          attributes: {'data-version-status': version.status.name},
          child: _t(switch (version.designTrend) {
            GalleryDesignTrend.regressed || GalleryDesignTrend.resolved =>
              '버전 ${version.summary} · ${version.designTrend!.label}',
            _ when version.status == GalleryVersionStatus.unchanged =>
              '디자인 원본 변경',
            _ => '버전 ${version.summary}',
          }),
        ),
      if (failed)
        Badge(
          tone: CoreBadgeTone.destructive,
          variant: CoreBadgeVariant.filled,
          child: _t('실패'),
        ),
      if (image.overflowCount > 0)
        Badge(
          tone: CoreBadgeTone.destructive,
          variant: CoreBadgeVariant.filled,
          child: _t('오버플로 ${image.overflowCount}'),
        ),
    ];
    if (image.path.isEmpty) {
      return Component.fragment([
        _e('div', classes: 'shot missing', [
          ...flags,
          _e('span', [_t('캡처 없음')]),
        ]),
        _errors(image),
      ]);
    }
    return Component.fragment([
      Button(
        variant: CoreButtonVariant.outline,
        classes: failed ? 'shot failed' : 'shot',
        buttonStyle: const CoreButtonStyle(
          padding: CoreEdgeInsets.zero,
          borderRadius: CoreBorderRadius.all(CoreRadius.radius6),
        ),
        onPressed: () => onOpen(data.imageIndices[image]!),
        id: 'shot-${data.imageIndices[image]}',
        attributes: {
          'data-index': '${data.imageIndices[image]}',
          'aria-label': '${scenario.name} — ${image.label} 크게 보기',
          'aria-haspopup': 'dialog',
        },
        child: _e('span', classes: 'shot-content', [
          if (flags.isNotEmpty) _e('span', classes: 'shot-flags', flags),
          _e(
            'img',
            [],
            attributes: {
              'src': data.imageUrl(image),
              'alt': '${scenario.name} — ${image.label}',
              'loading': 'lazy',
              'decoding': 'async',
              if (image.width case final width?) 'width': '$width',
              if (image.height case final height?) 'height': '$height',
            },
          ),
        ]),
      ),
      _errors(image),
    ]);
  }

  Component _errors(GalleryImage image) => image.errors.isEmpty
      ? const Component.fragment([])
      : _disclosure(_t('오류 ${image.errors.length}'), [
          _e('ul', [
            for (final error in image.errors) _e('li', [_t(error)]),
          ]),
        ], classes: 'errors');
}

class _GalleryViewState extends State<GalleryView> {
  // The design filter updates visibility in CSS so the current result DOM and
  // image buttons stay mounted.
  late var _layout = component._layout();

  @override
  void didUpdateComponent(GalleryView oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (oldComponent.data != component.data ||
        oldComponent.onOpen != component.onOpen ||
        oldComponent._layoutFilters != component._layoutFilters) {
      _layout = component._layout();
    }
  }

  @override
  Component build(BuildContext context) => _e(
    'div',
    id: 'gallery-page',
    attributes: {
      'data-design-only': '${component.filters.designOnly}',
      'data-versions': '${component.catalog.baselines.isNotEmpty}',
      'data-empty':
          '${component._visibleCount == 0 && (component.filters.designOnly || component._removed.isEmpty)}',
    },
    [component._header(), component._toolbar(), _layout],
  );
}

class _MatrixLayout {
  const _MatrixLayout({
    required this.devices,
    required this.columns,
    required this.samples,
    required this.cells,
  });

  final List<String> devices;
  final List<String> columns;
  final Map<String, GalleryImage> samples;
  final Map<String, GalleryImage> cells;

  Iterable<GalleryImage> get images sync* {
    for (final device in devices) {
      for (final column in columns) {
        if (cells['$device\u0000$column'] case final image?) yield image;
      }
    }
  }
}

Component _disclosure(
  Component label,
  List<Component> children, {
  String? classes,
  bool expanded = false,
}) => Collapsible(
  classes: classes,
  trigger: label,
  content: Component.fragment(children),
  expanded: expanded,
);

String _plainHeading(GalleryScenario scenario) =>
    '${scenario.suite} / ${scenario.name}';

bool _hasDesignDifference(GalleryImage image) =>
    image.designComparison?.hasDifference ?? false;

Map<String, String> _imageAttributes(GalleryImage image, String? baseline) => {
  'data-device': image.device ?? '',
  'data-variant-theme': image.theme ?? '',
  'data-locale': image.locale ?? '',
  'data-status': image.status.name,
  'data-version-status': ?image.versions[baseline]?.status.name,
  'data-design-status': image.designComparison?.designStatus ?? '',
  'data-design-match': '${_hasDesignDifference(image)}',
};

Component _t(String value) => Component.text(value);

Component _e(
  String tag,
  List<Component> children, {
  String? id,
  String? classes,
  Key? key,
  Map<String, String>? attributes,
}) => Component.element(
  tag: tag,
  key: key,
  id: id,
  classes: classes,
  attributes: attributes,
  children: children,
);

List<T> _firstSeen<T>(Iterable<T> values) {
  final seen = <T>{};
  return [
    for (final value in values)
      if (seen.add(value)) value,
  ];
}

List<T> _orderOf<T>(List<T>? declared, Iterable<T> values) =>
    declared != null && declared.isNotEmpty ? declared : _firstSeen(values);

int Function(Object value) _rank<T>(List<T> order) => (value) {
  final index = order.indexOf(value as T);
  return index < 0 ? order.length : index;
};

List<T> _sorted<T, K extends Object>(
  List<T> items,
  List<int Function(K value)> ranks,
  List<K> Function(T item) keys,
) {
  final position = {for (var i = 0; i < items.length; i++) items[i]: i};
  return [...items]..sort((leftItem, rightItem) {
    final left = keys(leftItem);
    final right = keys(rightItem);
    for (var i = 0; i < ranks.length; i++) {
      final order = ranks[i](left[i]).compareTo(ranks[i](right[i]));
      if (order != 0) return order;
    }
    return position[leftItem]!.compareTo(position[rightItem]!);
  });
}
