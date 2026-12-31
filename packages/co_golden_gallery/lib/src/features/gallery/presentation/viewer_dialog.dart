// Internal gallery feature types.
// ignore_for_file: public_member_api_docs

import 'package:coui_web/coui_web.dart';
import 'package:universal_web/web.dart' as web;

import '../../../design_analysis.dart';
import '../../../version_comparison.dart';
import '../application/viewer_cubit.dart';
import '../data/gallery_page_data.dart';
import 'viewer_marks.dart';

class ViewerDialog extends StatefulComponent {
  const ViewerDialog({
    required this.cubit,
    required this.previews,
    required this.onClose,
    required this.onStep,
    this.onTarget,
    super.key,
  });

  final ViewerCubit cubit;
  final List<JsonObject> previews;
  final void Function() onClose;
  final void Function(int) onStep;

  /// Compares with a version label, or with the design for null.
  final void Function(String?)? onTarget;

  @override
  State<ViewerDialog> createState() => _ViewerDialogState();
}

class _ViewerDialogState extends State<ViewerDialog> {
  late final void Function() _unsubscribe;
  ViewerState? _lastOpen;

  @override
  void initState() {
    super.initState();
    var previous = component.cubit.stateValue;
    if (previous.index != null) _lastOpen = previous;
    _unsubscribe = component.cubit.state.subscribe((state) {
      if (state == previous) return;
      previous = state;
      if (state.index != null) _lastOpen = state;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _unsubscribe();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final state = _lastOpen;
    return Dialog(
      id: 'viewer',
      open: component.cubit.stateValue.index != null,
      onClose: component.onClose,
      onKeyDown: (event) {
        if (event.defaultPrevented) return;
        final target = event.target as web.Element?;
        if (target?.closest('#analysis-panel') case final panel?) {
          _moveFindingFocus(event, panel);
          return;
        }
        if (target?.closest('input, [role="slider"]') != null) return;
        switch (event.key) {
          case 'ArrowLeft':
            event.preventDefault();
            component.onStep(-1);
          case 'ArrowRight':
            event.preventDefault();
            component.onStep(1);
        }
      },
      dialogStyle: _dialogStyle,
      title: state == null ? null : _title(component.previews[state.index!]),
      trailing: _actions(),
      content: state == null
          ? null
          : _content(component.previews[state.index!], state),
    );
  }

  void _moveFindingFocus(web.KeyboardEvent event, web.Element panel) {
    final offset = switch (event.key) {
      'ArrowDown' => 1,
      'ArrowUp' => -1,
      _ => 0,
    };
    if (offset == 0) return;
    final findings = panel.querySelectorAll(
      'button[data-finding], button[data-region]',
    );
    final buttons = <web.HTMLElement>[];
    for (var index = 0; index < findings.length; index++) {
      final button = findings.item(index)! as web.HTMLElement;
      if (button.closest('[inert]') == null) buttons.add(button);
    }
    final current = buttons.indexWhere(
      (candidate) => candidate == web.document.activeElement,
    );
    if (current < 0) return;
    event.preventDefault();
    buttons[(current + offset) % buttons.length].focus();
  }

  Component _title(JsonObject item) => _el('div', [
    _el('p', [Text(item['title'] as String)], id: 'viewer-title'),
    _el('p', [
      Text('${item['label']}${item['status'] == 'failed' ? ' · 실패' : ''}'),
    ], id: 'viewer-label'),
  ]);

  Component _actions() => _el('div', [
    galleryViewerButton(
      'viewer-prev',
      '이전 이미지',
      const Icon(LucideIcons.chevronLeft),
      () => component.onStep(-1),
    ),
    galleryViewerButton(
      'viewer-next',
      '다음 이미지',
      const Icon(LucideIcons.chevronRight),
      () => component.onStep(1),
    ),
    galleryViewerButton(
      'viewer-close',
      '닫기',
      const Icon(LucideIcons.x),
      component.onClose,
    ),
  ], classes: 'viewer-actions');

  Component _content(JsonObject item, ViewerState state) {
    final reference = item['design'] as JsonObject?;
    final version = viewerVersion(item, state.target);
    // A new variant, for example, has a version entry but no earlier image.
    final design = version == null
        ? reference
        : version['reference'] == null
        ? null
        : version;
    final analysis = design?['analysis'] as JsonObject?;
    final errors = (item['errors'] as List<Object?>).cast<String>();
    return Component.fragment([
      if (errors.isNotEmpty)
        _el('ul', [
          for (final error in errors) _el('li', [Text(error)]),
        ], id: 'viewer-errors'),
      if (reference != null || version != null)
        _compareTools(item, design, version, analysis, state),
      _el(
        'div',
        [
          ViewerStage(
            item: item,
            design: design,
            analysis: analysis,
            state: state,
          ),
          if (analysis != null) _analysisPanel(analysis, state),
        ],
        id: 'viewer-body',
        classes: 'viewer-body${analysis != null ? ' has-analysis' : ''}',
      ),
    ]);
  }

  Component _compareTools(
    JsonObject item,
    JsonObject? design,
    JsonObject? version,
    JsonObject? analysis,
    ViewerState state,
  ) {
    final sizeMismatch = design?['status'] == 'sizeMismatch';
    final versions = item['versions'] as JsonObject? ?? const {};
    return _el(
      'div',
      [
        if (versions.isNotEmpty)
          Select<String>(
            id: 'compare-target',
            classes: 'gallery-select',
            size: CoreSelectSize.sm,
            label: '비교 대상',
            value: version == null ? '' : state.target!,
            onChanged: (value) =>
                component.onTarget?.call(value.isEmpty ? null : value),
            items: [
              if (item['design'] case final JsonObject reference)
                CoreSelectItem(
                  value: '',
                  label: viewerReferenceTitle(reference),
                ),
              for (final label in versions.keys)
                CoreSelectItem(value: label, label: '이전 버전 · $label'),
            ],
          ),
        if (design != null)
          Select<CompareMode>(
            id: 'compare-mode',
            classes: 'gallery-select',
            size: CoreSelectSize.sm,
            label: version == null ? '디자인 비교 모드' : '버전 비교 모드',
            value: state.mode,
            onChanged: (value) {
              component.cubit.compare(value);
            },
            items: [
              for (final mode in CompareMode.values)
                CoreSelectItem(
                  value: mode,
                  label: mode == CompareMode.reference
                      ? viewerReferenceTitle(design)
                      : mode == CompareMode.render && version != null
                      ? '현재 버전'
                      : mode.label,
                  enabled: switch (mode) {
                    CompareMode.overlay => !sizeMismatch,
                    CompareMode.diff => !sizeMismatch && design['diff'] != null,
                    CompareMode.tolerant => analysis?['diff'] != null,
                    _ => true,
                  },
                ),
            ],
          ),
        if (state.mode == CompareMode.overlay)
          _el(
            'div',
            [
              _el('span', [
                const Text('구현 화면 투명도'),
              ], id: 'compare-opacity-label'),
              Slider(
                id: 'compare-opacity',
                max: 100,
                step: 1,
                value: state.opacity,
                onChanged: (value) => component.cubit.update(opacity: value),
              ),
              _el('output', [
                Text('${state.opacity.round()}%'),
              ], id: 'compare-opacity-value'),
            ],
            id: 'opacity-control',
            attributes: const {'role': 'group', 'aria-label': '구현 화면 투명도'},
          ),
        if (design != null)
          _el(
            'p',
            [
              Text(
                '${analysis == null ? '' : '정확한 픽셀: '}${design['summary']} · '
                '${version == null ? '원본' : '이전'} '
                '${design['referenceWidth']}×${design['referenceHeight']} / '
                '${version == null ? '구현' : '현재'} '
                '${design['renderWidth']}×${design['renderHeight']}'
                '${sizeMismatch ? ' · 크기가 달라 겹치기·픽셀 비교 불가 (자동 크기 조정 없음)' : ''}',
              ),
            ],
            id: 'compare-summary',
            attributes: {'data-status': design['status'] as String},
          ),
        if (design?['sourceUrl'] case final String url)
          _link(url, '디자인 원본 열기', id: 'compare-source'),
        if (version != null)
          if ([
                // The summary line above already covers comparable images.
                if (design == null) '${state.target} 대비 ${version['summary']}',
                if (version['designTrend'] case final String trend)
                  GalleryDesignTrend.values.byName(trend).label,
                if (version['designReferenceChanged'] == true) '디자인 원본도 변경됨',
              ]
              case final notes when notes.isNotEmpty)
            _el('p', [Text(notes.join(' · '))], id: 'compare-note'),
      ],
      id: 'compare-tools',
      classes: 'compare-tools',
    );
  }

  Component _analysisPanel(JsonObject analysis, ViewerState state) {
    final findings = analysisList(analysis, 'findings');
    final regions = analysisList(analysis, 'regions');
    final masks = analysisList(analysis, 'masks');
    final groups = <String, List<int>>{};
    for (final (index, finding) in findings.indexed) {
      groups.putIfAbsent(finding['category'] as String, () => []).add(index);
    }
    final categories = [
      ...galleryCategoryOrder,
      ...groups.keys.where(
        (category) => !galleryCategoryOrder.contains(category),
      ),
    ];
    final unexplained = regions
        .where((region) => region['unexplained'] == true)
        .length;
    final warningLines = (analysis['warnings'] as List<Object?>).cast<String>();
    final truncated = analysis['regionsTruncated'] as int;
    return _el(
      'aside',
      [
        _el(
          'p',
          [Text(analysis['line'] as String)],
          id: 'analysis-summary',
          attributes: {
            'aria-live': 'polite',
            'data-verdict': analysis['verdict'] as String,
          },
        ),
        _el('div', [
          Checkbox(
            id: 'show-regions',
            size: CoreComponentSize.sm,
            checked: state.showRegions,
            label: '픽셀 영역·가림 표시',
            checkboxStyle: const CoreCheckboxStyle(
              boxBorderColor: CoreColor.token(CoreColors.outline),
            ),
            onChanged: (value) => component.cubit.update(showRegions: value),
          ),
          if (analysis['report'] case final String url)
            _link(url, '분석 리포트 JSON', id: 'analysis-report'),
        ], classes: 'analysis-actions'),
        _el('p', [
          _el('span', [
            const Text('Figma 위치'),
          ], classes: 'legend legend-design'),
          _el('span', [const Text('구현 위치')], classes: 'legend legend-widget'),
          _el('span', [const Text('픽셀 영역')], classes: 'legend legend-region'),
          _el('span', [const Text('가림')], classes: 'legend legend-mask'),
        ], classes: 'mark-legend'),
        _el('div', [
          for (final category in categories)
            if (groups[category] case final indices?)
              _el('section', [
                _el('h3', [
                  Text(
                    '${galleryCategoryLabels[category] ?? category} ${indices.length}',
                  ),
                ]),
                _el('ul', [
                  for (final index in indices)
                    _finding(findings[index], index, state),
                ]),
                if (category == 'visual' && unexplained > indices.length)
                  _note(
                    '설명 없는 픽셀 영역 $unexplained개 중 ${indices.length}개만 지적 사항입니다. 전체는 아래 픽셀 영역 목록에 있습니다.',
                  ),
              ], classes: 'finding-group'),
          if (findings.isEmpty) _note('구조 지적 사항이 없습니다.'),
          if ((analysis['findingsTruncated'] as int) > 0)
            _note('나머지 ${analysis['findingsTruncated']}건은 분석 리포트 JSON에 있습니다.'),
        ], id: 'analysis-findings'),
        if (regions.isNotEmpty || masks.isNotEmpty)
          Collapsible(
            id: 'analysis-regions-box',
            classes: 'analysis-regions',
            trigger: Text(
              '픽셀 영역 ${regions.length}개'
              '${truncated > 0 ? ' (+$truncated)' : ''}'
              '${masks.isEmpty ? '' : ' · 가림 ${masks.length}개'}',
            ),
            content: _el('ul', [
              for (final (index, region) in regions.indexed)
                _region(region, index, state),
              for (final mask in masks)
                _el('li', [
                  Text(
                    '가림 · ${mask['reason']}${mask['source'] == null ? '' : ' (${mask['source']})'}',
                  ),
                ], classes: 'mask'),
            ], id: 'analysis-regions'),
          ),
        if (warningLines.isNotEmpty)
          _el(
            'ul',
            [
              for (final warning in warningLines) _el('li', [Text(warning)]),
            ],
            id: 'analysis-warnings',
            classes: 'analysis-warnings',
          ),
      ],
      id: 'analysis-panel',
      classes: 'analysis-panel',
      attributes: const {'aria-label': '디자인 차이 목록'},
    );
  }

  Component _finding(JsonObject finding, int index, ViewerState state) {
    final severity = finding['severity'] as String;
    final diffs = (finding['diffs'] as List<Object?>).cast<String>();
    final known = finding['known'] as JsonObject?;
    final design = finding['design'] as JsonObject?;
    final widget = finding['widget'] as JsonObject?;
    final implementation = finding['component'] as JsonObject?;
    return _el('li', [
      galleryAnalysisButton(
        classes: 'finding',
        attributes: {'data-finding': '$index', 'data-severity': severity},
        selected: state.selection == (kind: MarkKind.finding, index: index),
        onPressed: () => _select((kind: MarkKind.finding, index: index)),
        content: [
          _line(gallerySeverityLabels[severity] ?? severity, 'sev'),
          _line(finding['message'] as String, 'finding-message'),
          if (diffs.isNotEmpty) _line(diffs.join(' · '), 'finding-diffs'),
          if (design?['label'] case final String label)
            _line(label, 'finding-design'),
          if (widget?['label'] case final String label)
            _line('구현: $label', 'finding-widget'),
          if (implementation?['label'] case final String label)
            _line('컴포넌트: $label', 'finding-component'),
          if (finding['where'] case final String where)
            _el('code', [Text(where)], classes: 'finding-where'),
          if (finding['owner'] case final String owner)
            _line('고칠 곳: $owner', 'finding-owner'),
          if (finding['hint'] case final String hint)
            _line('고칠 방향: $hint', 'finding-hint'),
        ],
      ),
      if (known != null)
        _el('p', [
          Text('알려진 차이 · ${known['reason']}'),
          if (known['issue'] case final String url) ...[
            const Text(' '),
            _link(url, '추적 이슈'),
          ],
        ], classes: 'finding-known'),
    ], classes: known == null ? null : 'known');
  }

  Component _region(JsonObject region, int index, ViewerState state) {
    final known = region['known'] as JsonObject?;
    return _el('li', [
      galleryAnalysisButton(
        classes: 'region',
        attributes: {'data-region': '$index'},
        selected: state.selection == (kind: MarkKind.region, index: index),
        onPressed: () => _select((kind: MarkKind.region, index: index)),
        content: [
          _el('code', [Text(region['id'] as String)]),
          Text(region['label'] as String),
          if (region['unexplained'] == true)
            const Badge(
              tone: CoreBadgeTone.destructive,
              child: Text('설명 없는 픽셀 차이'),
            ),
          if (known != null) Badge(child: Text('알려진 차이 · ${known['reason']}')),
        ],
      ),
    ], classes: known == null ? null : 'known');
  }

  void _select(ViewerSelection selection) {
    if (component.cubit.stateValue.selection == selection) return;
    component.cubit.update(selection: selection);
    // Wait for Jaspr to paint the marks before scrolling the comparison.
    Future<void>.delayed(Duration.zero, () {
      final stage = web.document.getElementById('compare-stage');
      final mark = stage?.querySelector('.mark-selected');
      if (stage == null || mark == null) return;
      final bounds = mark.getBoundingClientRect();
      final viewport = stage.getBoundingClientRect();
      if (bounds.top < viewport.top || bounds.bottom > viewport.bottom) {
        stage.scrollTop +=
            bounds.top -
            viewport.top -
            ((viewport.height - bounds.height) / 2).clamp(0, double.infinity);
      }
      if (bounds.left < viewport.left || bounds.right > viewport.right) {
        stage.scrollLeft +=
            bounds.left -
            viewport.left -
            ((viewport.width - bounds.width) / 2).clamp(0, double.infinity);
      }
    });
  }
}

/// The comparison of a preview with version [label], if it has one.
JsonObject? viewerVersion(JsonObject item, String? label) => label == null
    ? null
    : (item['versions'] as JsonObject?)?[label] as JsonObject?;

const _dialogStyle = CoreDialogStyle(
  panelMaxWidth: 1200,
  panelPadding: CoreEdgeInsets.all(16),
  barrierColor: CoreColor.token(CoreColors.scrim),
  barrierOpacity: .75,
);

Button galleryViewerButton(
  String id,
  String label,
  Component icon,
  void Function() onPressed,
) => Button(
  id: id,
  variant: CoreButtonVariant.ghost,
  size: CoreComponentSize.sm,
  attributes: {'aria-label': label, 'title': label},
  onPressed: onPressed,
  child: icon,
);

Button galleryAnalysisButton({
  required String classes,
  required Map<String, String> attributes,
  required bool selected,
  required void Function() onPressed,
  required List<Component> content,
}) => Button(
  variant: CoreButtonVariant.outline,
  classes: 'analysis-item-button $classes',
  attributes: {...attributes, 'aria-pressed': '$selected'},
  expanded: true,
  onPressed: onPressed,
  onFocus: (focused) {
    if (focused) onPressed();
  },
  child: _el('span', content, classes: 'analysis-button-content'),
);

Component _link(String url, String label, {String? id}) => Link(
  id: id,
  href: url,
  external: true,
  underline: true,
  child: Text(label),
);
Component _note(String text) => _el('p', [Text(text)], classes: 'muted-note');
Component _line(String text, String classes) =>
    _el('span', [Text(text)], classes: classes);
Component _el(
  String tag,
  List<Component> children, {
  String? id,
  String? classes,
  Map<String, String>? attributes,
}) => Component.element(
  tag: tag,
  id: id,
  classes: classes,
  attributes: attributes,
  children: children,
);
