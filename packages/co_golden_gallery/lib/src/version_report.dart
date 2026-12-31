import 'markdown.dart';
import 'model.dart';
import 'version_comparison.dart';

const int _entryLimit = 100;
const int _regionLimit = 5;

typedef _Entry = (GalleryScenario, GalleryImage, GalleryVersionComparison);

List<_Entry> _changes(GalleryCatalog catalog, GalleryBaseline baseline) => [
  for (final scenario in catalog.scenarios)
    for (final image in scenario.images)
      if (image.versions[baseline.label] case final version?
          when version.hasChange)
        (scenario, image, version),
];

Map<GalleryDesignTrend, int> _trends(
  GalleryCatalog catalog,
  GalleryBaseline baseline,
) {
  final counts = {for (final trend in GalleryDesignTrend.values) trend: 0};
  for (final image in catalog.scenarios.expand((s) => s.images)) {
    final trend = image.versions[baseline.label]?.designTrend;
    if (trend != null) counts[trend] = counts[trend]! + 1;
  }
  return counts;
}

/// Machine-readable version comparison of [catalog], one entry per baseline.
///
/// `changes` lists every variant that needs a look, including variants whose
/// render is unchanged while its agreement with the design moved.
List<Map<String, Object?>> galleryVersionSummary(
  GalleryCatalog catalog, {
  String? currentVersion,
}) => [
  for (final baseline in catalog.baselines)
    {
      'baseline': baseline.label,
      'current': currentVersion,
      'counts': {
        for (final MapEntry(:key, :value)
            in catalog.versionCounts(baseline).entries)
          key.name: value,
      },
      'designTrends': {
        for (final MapEntry(:key, :value) in _trends(catalog, baseline).entries)
          key.name: value,
      },
      'changes': [
        for (final (scenario, image, version) in _changes(catalog, baseline))
          {
            'suite': scenario.suite,
            'scenario': scenario.name,
            'variant': image.label,
            'file': image.name,
            'status': version.status.name,
            'differenceRatio': version.differenceRatio,
            'differentPixels': version.differentPixels,
            'totalPixels': version.totalPixels,
            'diff': version.diff,
            'regionCount': version.regionCount,
            'regions': [
              for (final region in version.regions)
                {
                  'x': region.x,
                  'y': region.y,
                  'width': region.width,
                  'height': region.height,
                  'pixels': region.pixels,
                },
            ],
            'before': version.status == GalleryVersionStatus.added
                ? null
                : {
                    'image': version.image,
                    'width': version.width,
                    'height': version.height,
                    'captureStatus': version.previousStatus.name,
                    'designStatus': version.previousDesignStatus,
                  },
            'after': {
              'image': image.path.isEmpty ? null : image.path,
              'width': version.currentWidth ?? image.width,
              'height': version.currentHeight ?? image.height,
              'captureStatus': image.status.name,
              'designStatus': image.designComparison?.designStatus,
            },
            'designTrend': version.designTrend?.name,
            'designReferenceChanged': version.designReferenceChanged,
          },
        for (final scenario in baseline.removed)
          for (final image in scenario.images)
            {
              'suite': scenario.suite,
              'scenario': scenario.name,
              'variant': image.label,
              'file': image.name,
              'status': GalleryVersionStatus.removed.name,
              'before': {
                'image': image.path.isEmpty ? null : image.path,
                'width': image.width,
                'height': image.height,
              },
              'after': null,
            },
      ],
    },
];

/// Renders the version comparison as Markdown, for pull request comments,
/// release notes, and AI agents.
///
/// Variants that newly disagree with the design come first, then changed
/// renders with the largest pixel ratio first.
String renderGalleryVersionReport(
  GalleryCatalog catalog, {
  String title = '버전 변경 리포트',
  String? currentVersion,
}) {
  final out = StringBuffer()..writeln('# ${markdownText(title)}');
  final current = markdownText(currentVersion ?? '현재');
  if (catalog.baselines.isEmpty) {
    out
      ..writeln()
      ..writeln('비교한 이전 버전이 없습니다. `--baseline <버전>=<캡처 폴더>`로 지정합니다.');
  }
  for (final baseline in catalog.baselines) {
    final counts = catalog.versionCounts(baseline);
    final trends = _trends(catalog, baseline);
    final changes = _changes(catalog, baseline);
    out
      ..writeln()
      ..writeln('## ${markdownText(baseline.label)} → $current')
      ..writeln()
      ..writeln(
        '- 이전 버전 렌더링 대비: ${[for (final MapEntry(:key, :value) in counts.entries) '${key.label} $value'].join(' · ')}',
      );
    if (trends.values.any((count) => count > 0)) {
      out.writeln(
        '- 디자인 대비: ${[for (final MapEntry(:key, :value) in trends.entries) '${key.label} $value'].join(' · ')}',
      );
    }
    if (changes.isEmpty && baseline.removed.isEmpty) {
      out
        ..writeln()
        ..writeln('달라진 화면이 없습니다.');
      continue;
    }

    final regressed = [
      for (final entry in changes)
        if (entry.$3.designTrend == GalleryDesignTrend.regressed) entry,
    ];
    _section(out, '디자인과 새로 어긋난 화면', regressed);
    for (final status in [
      GalleryVersionStatus.undetermined,
      GalleryVersionStatus.sizeChanged,
      GalleryVersionStatus.changed,
      GalleryVersionStatus.added,
    ]) {
      _section(
        out,
        '${status.label} 화면',
        [
          for (final entry in changes)
            if (entry.$3.status == status &&
                entry.$3.designTrend != GalleryDesignTrend.regressed)
              entry,
        ]..sort(
          (a, b) =>
              (b.$3.differenceRatio ?? 0).compareTo(a.$3.differenceRatio ?? 0),
        ),
      );
    }
    _section(out, '렌더링은 같고 디자인 비교만 바뀐 화면', [
      for (final entry in changes)
        if (entry.$3.status == GalleryVersionStatus.unchanged &&
            entry.$3.designTrend != GalleryDesignTrend.regressed)
          entry,
    ]);
    if (baseline.removed.isNotEmpty) {
      out
        ..writeln()
        ..writeln('### 삭제 화면 ${baseline.removedCount}건')
        ..writeln();
      final removed = [
        for (final scenario in baseline.removed)
          for (final image in scenario.images) _title(scenario, image),
      ];
      for (final title in removed.take(_entryLimit)) {
        out.writeln('- ${markdownText(title)}');
      }
      _more(out, removed.length);
    }
  }
  return out.toString();
}

void _section(StringBuffer out, String heading, List<_Entry> entries) {
  if (entries.isEmpty) return;
  out
    ..writeln()
    ..writeln('### $heading ${entries.length}건')
    ..writeln();
  for (final (scenario, image, version) in entries.take(_entryLimit)) {
    final size = version.status == GalleryVersionStatus.sizeChanged
        ? ' (${version.width}×${version.height} → '
              '${version.currentWidth}×${version.currentHeight})'
        : '';
    out.writeln(
      '- **${markdownText(_title(scenario, image))}** — ${version.summary}$size',
    );
    if (version.designTrend case final trend?) {
      final design = image.designComparison!;
      out.writeln(
        '  - 디자인: ${trend.label} · 이전 '
        '${_designLabel(version.previousDesignStatus)} → 현재 '
        '${_designLabel(design.designStatus)}'
        '${version.designReferenceChanged == true ? ' · 디자인 원본도 변경됨' : ''}',
      );
    }
    if (version.regions.isNotEmpty) {
      final more = version.regionCount - _regionLimit;
      out.writeln(
        '  - 바뀐 영역(px): ${[for (final r in version.regions.take(_regionLimit)) 'x ${r.x}, y ${r.y}, ${r.width}×${r.height}'].join(' / ')}'
        '${more > 0 ? ' 외 $more곳' : ''}',
      );
    }
    if (version.diff case final diff?) {
      out.writeln('  - 차이 이미지: ${markdownCode(diff)}');
    }
  }
  _more(out, entries.length);
}

void _more(StringBuffer out, int count) {
  if (count > _entryLimit) {
    out.writeln('- 나머지 ${count - _entryLimit}건은 `--summary` JSON에 있습니다.');
  }
}

String _title(GalleryScenario scenario, GalleryImage image) =>
    '${scenario.suite} / ${scenario.name} · ${image.label}';

String _designLabel(String? status) => switch (status) {
  'pass' || 'matched' => '일치',
  'fail' || 'different' => '불일치',
  'sizeMismatch' => '크기 다름',
  'undetermined' => '판정 불가',
  _ => '기록 없음',
};
