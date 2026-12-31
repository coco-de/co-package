// Internal gallery feature types.
// ignore_for_file: public_member_api_docs

import '../../../design_analysis.dart';
import '../../../design_comparison.dart';
import '../../../model.dart';
import '../../../version_comparison.dart';

typedef JsonObject = Map<String, Object?>;

class GalleryPageData {
  const GalleryPageData({
    required this.catalog,
    required this.title,
    required this.plainTitle,
    required this.metadata,
    required this.links,
    required this.generatedAt,
    required this.imageUrl,
    required this.imageIndices,
    required this.previews,
    this.currentVersion,
  });

  factory GalleryPageData.fromJson(JsonObject json, List<JsonObject> previews) {
    final indices = <GalleryImage, int>{};

    GalleryImage readImage(JsonObject json) {
      final index = json['preview'] as int?;
      final preview = index == null ? null : previews[index];
      final design =
          preview?['design'] as JsonObject? ?? json['design'] as JsonObject?;
      final image = GalleryImage(
        name: json['name'] as String,
        path: preview?['src'] as String? ?? '',
        device: json['device'] as String?,
        theme: json['theme'] as String?,
        locale: json['locale'] as String?,
        textScale: (json['textScale'] as num?)?.toDouble(),
        status: GalleryStatus.values.byName(json['status'] as String),
        overflowCount: json['overflowCount'] as int,
        errors: ((preview?['errors'] ?? json['errors']) as List<Object?>)
            .cast<String>(),
        width: json['width'] as int?,
        height: json['height'] as int?,
        designComparison: design == null ? null : _comparison(design),
        versions: {
          for (final MapEntry(:key, :value)
              in ((preview?['versions'] ?? json['versions']) as JsonObject? ??
                      const {})
                  .entries)
            key: _version(value! as JsonObject),
        },
      );
      if (index != null) indices[image] = index;
      return image;
    }

    GalleryScenario readScenario(JsonObject scenario) => GalleryScenario(
      suite: scenario['suite'] as String,
      name: scenario['name'] as String,
      description: scenario['description'] as String?,
      fromManifest: scenario['matrix'] as bool,
      axes: switch (scenario['axes']) {
        final JsonObject axes => GalleryAxes(
          devices: (axes['devices'] as List<Object?>).cast<String>(),
          themes: (axes['themes'] as List<Object?>).cast<String>(),
          locales: (axes['locales'] as List<Object?>).cast<String>(),
          textScales: (axes['textScales'] as List<Object?>)
              .cast<num>()
              .map((n) => n.toDouble())
              .toList(),
        ),
        _ => null,
      },
      images: [
        for (final entry
            in (scenario['images'] as List<Object?>).cast<JsonObject>())
          readImage(entry),
      ],
    );

    return GalleryPageData(
      catalog: GalleryCatalog(
        [
          for (final scenario
              in (json['scenarios'] as List<Object?>).cast<JsonObject>())
            readScenario(scenario),
        ],
        baselines: [
          for (final baseline
              in (json['baselines'] as List<Object?>).cast<JsonObject>())
            GalleryBaseline(
              label: baseline['label'] as String,
              removed: [
                for (final scenario
                    in (baseline['removed'] as List<Object?>)
                        .cast<JsonObject>())
                  readScenario(scenario),
              ],
            ),
        ],
      ),
      title: json['title'] as String,
      plainTitle: json['plainTitle'] as String,
      metadata: _pairs(json['metadata'] as List<Object?>),
      links: _pairs(json['links'] as List<Object?>),
      generatedAt: DateTime.parse(json['generatedAt'] as String),
      imageUrl: (image) => image.path,
      imageIndices: indices,
      previews: previews,
      currentVersion: json['currentVersion'] as String?,
    );
  }

  final GalleryCatalog catalog;
  final String title;
  final String plainTitle;
  final List<(String, String)> metadata;
  final List<(String, String)> links;
  final DateTime generatedAt;
  final String Function(GalleryImage) imageUrl;
  final Map<GalleryImage, int> imageIndices;
  final List<JsonObject> previews;
  final String? currentVersion;

  JsonObject toJson() => {
    'title': title,
    'plainTitle': plainTitle,
    'metadata': [
      for (final (name, value) in metadata) [name, value],
    ],
    'links': [
      for (final (name, url) in links) [name, url],
    ],
    'generatedAt': generatedAt.toIso8601String(),
    'currentVersion': ?currentVersion,
    'scenarios': [
      for (final scenario in catalog.scenarios) _scenarioJson(scenario),
    ],
    'baselines': [
      for (final baseline in catalog.baselines)
        {
          'label': baseline.label,
          'removed': [
            for (final scenario in baseline.removed) _scenarioJson(scenario),
          ],
        },
    ],
  };

  JsonObject _scenarioJson(GalleryScenario scenario) => {
    'suite': scenario.suite,
    'name': scenario.name,
    'description': scenario.description,
    'matrix': scenario.fromManifest,
    if (scenario.axes case final axes?)
      'axes': {
        'devices': axes.devices,
        'themes': axes.themes,
        'locales': axes.locales,
        'textScales': axes.textScales,
      },
    'images': [
      for (final image in scenario.images)
        {
          'name': image.name,
          'device': ?image.device,
          'theme': ?image.theme,
          'locale': ?image.locale,
          'textScale': ?image.textScale,
          'status': image.status.name,
          'overflowCount': image.overflowCount,
          'width': ?image.width,
          'height': ?image.height,
          if (imageIndices[image] case final index?)
            'preview': index
          else ...{
            'errors': image.errors,
            if (image.designComparison case final design?)
              'design': designJson(design, imageUrl),
            if (image.versions.isNotEmpty)
              'versions': versionsJson(image, imageUrl),
          },
        },
    ],
  };

  static List<(String, String)> _pairs(List<Object?> entries) => [
    for (final entry in entries.cast<List<Object?>>())
      (entry[0] as String, entry[1] as String),
  ];

  // The browser needs only what the thumbnails and filters show; the viewer
  // reads the rest from the preview entry.
  static GalleryVersionComparison _version(JsonObject json) =>
      GalleryVersionComparison(
        status: GalleryVersionStatus.values.byName(json['version'] as String),
        differentPixels: json['differentPixels'] as int?,
        totalPixels: json['totalPixels'] as int?,
        designTrend: switch (json['designTrend']) {
          final String trend => GalleryDesignTrend.values.byName(trend),
          _ => null,
        },
        designReferenceChanged: json['designReferenceChanged'] as bool?,
      );

  static GalleryDesignComparison _comparison(JsonObject json) =>
      GalleryDesignComparison(
        reference: json['reference'] as String,
        label: json['label'] as String,
        status: json['status'] as String,
        referenceWidth: json['referenceWidth'] as int,
        referenceHeight: json['referenceHeight'] as int,
        renderWidth: json['renderWidth'] as int,
        renderHeight: json['renderHeight'] as int,
        differenceRatio: (json['ratio'] as num?)?.toDouble(),
        analysis: switch (json['analysis']) {
          final JsonObject analysis => GalleryDesignAnalysis(
            verdict: analysis['verdict'] as String,
            pixelStatus: analysis['pixelStatus'] as String?,
            report: analysis['report'] as String,
            errors: analysis['errors'] as int,
            warnings: analysis['warningCount'] as int,
            known: analysis['known'] as int,
          ),
          _ => null,
        },
      );
}

JsonObject designJson(
  GalleryDesignComparison design,
  String Function(GalleryImage) imageUrl,
) => {
  'reference': imageUrl(
    GalleryImage(name: design.label, path: design.reference),
  ),
  'label': design.label,
  'sourceUrl': design.sourceUrl,
  'status': design.status,
  'summary': design.summary,
  'ratio': design.differenceRatio,
  'referenceWidth': design.referenceWidth,
  'referenceHeight': design.referenceHeight,
  'renderWidth': design.renderWidth,
  'renderHeight': design.renderHeight,
  'diff': design.diff == null
      ? null
      : imageUrl(GalleryImage(name: 'diff', path: design.diff!)),
  if (design.analysis case final analysis?)
    'analysis': {
      'verdict': analysis.verdict,
      'pixelStatus': analysis.pixelStatus,
      'summary': analysis.summary,
      'line': analysis.line,
      'errors': analysis.errors,
      'warningCount': analysis.warnings,
      'known': analysis.known,
      'report': imageUrl(GalleryImage(name: 'report', path: analysis.report)),
      'diff': analysis.diff == null
          ? null
          : imageUrl(GalleryImage(name: 'analysis', path: analysis.diff!)),
      if (analysis.details case final details?)
        ...details.toViewJson()
      else ...{
        'findings': const <Object?>[],
        'findingsTruncated': 0,
        'regions': const <Object?>[],
        'regionsTruncated': 0,
        'masks': const <Object?>[],
        'warnings': const ['분석 리포트 파일이 없어 지적 사항을 보여 줄 수 없습니다.'],
      },
    },
};

/// Version comparisons of [image] by baseline label. Viewable entries carry
/// the same keys as [designJson], so the viewer compares both alike.
JsonObject versionsJson(
  GalleryImage image,
  String Function(GalleryImage) imageUrl,
) => {
  for (final MapEntry(key: label, value: version) in image.versions.entries)
    label: {
      'version': version.status.name,
      'summary': version.summary,
      'differentPixels': ?version.differentPixels,
      'totalPixels': ?version.totalPixels,
      'designTrend': ?version.designTrend?.name,
      'designReferenceChanged': ?version.designReferenceChanged,
      if (version.isViewable && image.path.isNotEmpty) ...{
        'label': label,
        'status': switch (version.status) {
          GalleryVersionStatus.unchanged => 'matched',
          GalleryVersionStatus.sizeChanged => 'sizeMismatch',
          _ => 'different',
        },
        'reference': imageUrl(GalleryImage(name: label, path: version.image!)),
        'diff': version.diff == null
            ? null
            : imageUrl(GalleryImage(name: 'diff', path: version.diff!)),
        'referenceWidth': version.width,
        'referenceHeight': version.height,
        'renderWidth': version.currentWidth,
        'renderHeight': version.currentHeight,
      },
    },
};
