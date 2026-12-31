// Internal gallery feature types.
// ignore_for_file: public_member_api_docs

import 'dart:math' as math;

import 'package:coui_web/coui_web.dart';

import '../application/viewer_cubit.dart';
import '../data/gallery_page_data.dart';

class ViewerStage extends StatelessComponent {
  const ViewerStage({
    required this.item,
    required this.design,
    required this.analysis,
    required this.state,
    super.key,
  });

  final JsonObject item;
  final JsonObject? design;
  final JsonObject? analysis;
  final ViewerState state;

  @override
  Component build(BuildContext context) {
    final mode = state.mode;
    final marks = _marks(analysis, state);
    return Component.element(
      tag: 'div',
      id: 'compare-stage',
      attributes: {'data-mode': mode.name},
      styles: Styles(raw: {'--render-opacity': '${state.opacity / 100}'}),
      children: [
        if (mode == CompareMode.reference ||
            mode == CompareMode.overlay ||
            mode == CompareMode.split)
          _frame(
            'reference',
            viewerReferenceTitle(design!),
            design!['reference'] as String,
            viewerReferenceTitle(design!),
            marks[_Layer.reference],
          ),
        if (mode == CompareMode.render ||
            mode == CompareMode.overlay ||
            mode == CompareMode.split)
          _frame(
            'render',
            design?['version'] == null ? '실제 구현' : '현재 버전',
            item['src'] as String,
            '${item['title']} — ${item['label']}',
            marks[_Layer.render],
          ),
        if (mode == CompareMode.diff || mode == CompareMode.tolerant)
          _frame(
            'diff',
            mode == CompareMode.tolerant
                ? '허용 오차 차이 · 빨강 차이 · 노랑 안티앨리어싱 · 파랑 가림'
                : 'RGBA 완전 일치 기준 차이 · 자홍 차이',
            (mode == CompareMode.tolerant ? analysis!['diff'] : design!['diff'])
                as String,
            mode.label,
            marks[_Layer.diff],
          ),
      ],
    );
  }

  Component _frame(
    String pane,
    String title,
    String src,
    String alt,
    _MarkLayer? marks,
  ) => Component.element(
    tag: 'figure',
    id: '$pane-pane',
    children: [
      Component.element(tag: 'figcaption', children: [Text(title)]),
      Component.element(
        tag: 'div',
        classes: 'frame',
        children: [
          Component.element(
            tag: 'img',
            id: pane == 'render' ? 'viewer-image' : 'viewer-$pane',
            attributes: {'src': src, 'alt': alt},
          ),
          Component.element(
            tag: 'svg',
            id: '$pane-marks',
            classes: 'marks',
            attributes: {
              'aria-hidden': 'true',
              'focusable': 'false',
              'preserveAspectRatio': 'none',
              if (marks?.size case [final width, final height])
                'viewBox': '0 0 $width $height',
            },
            children: marks?.rects ?? const [],
          ),
        ],
      ),
    ],
  );
}

/// Caption of the image the capture is compared with: a design reference, or
/// an earlier version.
String viewerReferenceTitle(JsonObject compared) => compared['version'] == null
    ? '${compared['label']} 원본'
    : '이전 버전 · ${compared['label']}';

enum _Layer { reference, render, diff }

class _MarkLayer {
  _MarkLayer(this.size);
  final List<num>? size;
  final rects = <Component>[];
}

List<JsonObject> analysisList(JsonObject analysis, String key) =>
    (analysis[key] as List<Object?>).cast<JsonObject>();

Map<_Layer, _MarkLayer> _marks(JsonObject? analysis, ViewerState state) {
  if (analysis == null) return const {};
  final compared = _size(analysis['comparedSize']);
  final design =
      _size(analysis['designSize']) ??
      compared ??
      _size(analysis['renderSize']);
  final render = _size(analysis['renderSize']) ?? design;
  final diff = compared ?? design;
  final layers = {
    _Layer.reference: _MarkLayer(design),
    _Layer.render: _MarkLayer(render),
    _Layer.diff: _MarkLayer(diff),
  };
  final designLayers = [
    _Layer.reference,
    _Layer.diff,
    if (_sameSize(design, render)) _Layer.render,
  ];
  final renderLayers = [
    _Layer.render,
    if (_sameSize(design, render)) ...[_Layer.reference, _Layer.diff],
  ];
  final regionLayers = [
    _Layer.reference,
    _Layer.diff,
    if (_sameSize(diff, render)) _Layer.render,
  ];

  void draw(List<_Layer> targets, Object? rect, String classes) {
    if (rect case final List<Object?> points when points.length == 4) {
      for (final layer in targets) {
        layers[layer]!.rects.add(
          Component.element(
            tag: 'rect',
            classes: classes,
            attributes: {
              'x': '${points[0]}',
              'y': '${points[1]}',
              'width': '${math.max(points[2] as num, .5)}',
              'height': '${math.max(points[3] as num, .5)}',
            },
          ),
        );
      }
    }
  }

  final regions = analysisList(analysis, 'regions');
  if (state.showRegions) {
    for (final mask in analysisList(analysis, 'masks')) {
      draw(regionLayers, mask['rect'], 'mark-mask');
    }
    for (final region in regions) {
      draw(
        regionLayers,
        region['rect'],
        region['known'] == null ? 'mark-region' : 'mark-region known',
      );
    }
  }

  final selection = state.selection;
  if (selection == null) return layers;
  if (selection.kind == MarkKind.region) {
    draw(
      regionLayers,
      regions[selection.index]['rect'],
      'mark-region mark-selected',
    );
    return layers;
  }
  final finding = analysisList(analysis, 'findings')[selection.index];
  final designRect = (finding['design'] as JsonObject?)?['rect'];
  final widgetRect = (finding['widget'] as JsonObject?)?['rect'];
  final componentRect = (finding['component'] as JsonObject?)?['rect'];
  final visual = finding['category'] == 'visual' && finding['rect'] != null;
  final selected = visual ? '' : ' mark-selected';
  draw(renderLayers, componentRect, 'mark-component');
  draw(designLayers, designRect, 'mark-design$selected');
  draw(renderLayers, widgetRect, 'mark-widget$selected');
  if (visual) {
    draw(regionLayers, finding['rect'], 'mark-region mark-selected');
  } else if (designRect == null && widgetRect == null) {
    draw(regionLayers, finding['rect'], 'mark-area mark-selected');
  }
  return layers;
}

List<num>? _size(Object? value) => switch (value) {
  [final num width, final num height] when width > 0 && height > 0 => [
    width,
    height,
  ],
  _ => null,
};

bool _sameSize(List<num>? a, List<num>? b) =>
    a != null &&
    b != null &&
    (a[0] - b[0]).abs() < 1 &&
    (a[1] - b[1]).abs() < 1;
