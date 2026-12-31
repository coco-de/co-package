import 'package:meta/meta.dart';

import 'design_comparison.dart';
import 'version_comparison.dart';

/// Outcome of one image, as far as the gallery knows it.
enum GalleryStatus {
  /// The run manifest reports the variant as passed.
  passed,

  /// The run manifest reports the variant as failed.
  failed,

  /// No manifest describes the image (for example a plain baseline PNG).
  unknown,
}

/// One image in the gallery.
@immutable
final class GalleryImage {
  /// Creates an image entry.
  const GalleryImage({
    required this.name,
    required this.path,
    this.device,
    this.theme,
    this.locale,
    this.textScale,
    this.platform,
    this.status = GalleryStatus.unknown,
    this.overflowCount = 0,
    this.errors = const [],
    this.width,
    this.height,
    this.designComparison,
    this.versions = const {},
  });

  /// File name without extension, for example `phone__dark__en`.
  final String name;

  /// Path relative to the source root, with `/` separators.
  final String path;

  /// Device name from the manifest.
  final String? device;

  /// Theme name from the manifest.
  final String? theme;

  /// Locale tag from the manifest.
  final String? locale;

  /// Text scale from the manifest.
  final double? textScale;

  /// Target platform from the manifest.
  final String? platform;

  /// Outcome from the manifest.
  final GalleryStatus status;

  /// Number of layout overflow errors reported while rendering.
  final int overflowCount;

  /// Error descriptions from the manifest.
  final List<String> errors;

  /// Pixel width read from the PNG header, if known.
  final int? width;

  /// Pixel height read from the PNG header, if known.
  final int? height;

  /// Design reference and exact-pixel result for this variant, when supplied.
  final GalleryDesignComparison? designComparison;

  /// Comparison with each earlier version, keyed by its label.
  final Map<String, GalleryVersionComparison> versions;

  /// This image with [versions] attached.
  GalleryImage withVersions(Map<String, GalleryVersionComparison> versions) =>
      GalleryImage(
        name: name,
        path: path,
        device: device,
        theme: theme,
        locale: locale,
        textScale: textScale,
        platform: platform,
        status: status,
        overflowCount: overflowCount,
        errors: errors,
        width: width,
        height: height,
        designComparison: designComparison,
        versions: versions,
      );

  /// Column key of the matrix grid: theme, locale, and text scale.
  String get columnKey => [
    theme ?? '',
    locale ?? '',
    if (textScale != null && textScale != 1) 'text ${_scale(textScale!)}x',
  ].where((part) => part.isNotEmpty).join(' · ');

  /// Human label of the variant, or the file name for plain images.
  String get label {
    final parts = [
      device,
      columnKey,
    ].whereType<String>().where((part) => part.isNotEmpty);
    return parts.isEmpty ? name : parts.join(' · ');
  }
}

/// Axis values a co_golden coverage declared, in declaration order.
///
/// Run manifests carry them under `plan.axes`. The gallery orders a
/// scenario's grid by them; without them it falls back to the order in which
/// each value first appears, which sampling and exclusion rules can scramble.
@immutable
final class GalleryAxes {
  /// Creates the axis lists.
  const GalleryAxes({
    this.devices = const [],
    this.themes = const [],
    this.locales = const [],
    this.textScales = const [],
  });

  /// Device names.
  final List<String> devices;

  /// Theme names.
  final List<String> themes;

  /// Locale tags.
  final List<String> locales;

  /// Text scale factors.
  final List<double> textScales;
}

/// A scenario and its images.
@immutable
final class GalleryScenario {
  /// Creates a scenario.
  const GalleryScenario({
    required this.suite,
    required this.name,
    required this.images,
    this.description,
    this.fromManifest = false,
    this.axes,
  });

  /// Suite of the scenario (usually the package).
  final String suite;

  /// Scenario name.
  final String name;

  /// Human description from the manifest.
  final String? description;

  /// Whether the images come from a co_golden run manifest. Such scenarios
  /// are shown as a device × variant grid.
  final bool fromManifest;

  /// Images in manifest (plan) order, or by name for plain images.
  final List<GalleryImage> images;

  /// Axis order declared by the coverage, when the manifest carries it.
  final GalleryAxes? axes;

  /// This scenario with other [images].
  GalleryScenario withImages(List<GalleryImage> images) => GalleryScenario(
    suite: suite,
    name: name,
    description: description,
    fromManifest: fromManifest,
    axes: axes,
    images: images,
  );

  /// Number of images whose manifest status is failed.
  int get failedCount =>
      images.where((image) => image.status == GalleryStatus.failed).length;

  /// Stable anchor for links, for example `auth--login`.
  String get anchor => '${_slug(suite)}--${_slug(name)}';
}

/// Everything a gallery shows.
@immutable
final class GalleryCatalog {
  /// Creates a catalog. Scenarios are expected in display order.
  const GalleryCatalog(this.scenarios, {this.baselines = const []});

  /// Scenarios grouped by suite, in display order.
  final List<GalleryScenario> scenarios;

  /// Earlier versions the images were compared with, in the given order.
  final List<GalleryBaseline> baselines;

  /// Variant counts of the comparison with [baseline], by status.
  Map<GalleryVersionStatus, int> versionCounts(GalleryBaseline baseline) {
    final counts = {
      for (final status in GalleryVersionStatus.values) status: 0,
    };
    for (final image in scenarios.expand((s) => s.images)) {
      final status = image.versions[baseline.label]?.status;
      if (status != null) counts[status] = counts[status]! + 1;
    }
    counts[GalleryVersionStatus.removed] = baseline.removedCount;
    return counts;
  }

  /// Variants that need a look against [baseline], removed ones included.
  int versionChangeCount(GalleryBaseline baseline) =>
      baseline.removedCount +
      scenarios
          .expand((s) => s.images)
          .where((image) => image.versions[baseline.label]?.hasChange ?? false)
          .length;

  /// Number of images.
  int get imageCount =>
      scenarios.fold(0, (sum, scenario) => sum + scenario.images.length);

  /// Number of failed images.
  int get failedCount =>
      scenarios.fold(0, (sum, scenario) => sum + scenario.failedCount);

  /// Captured variants with a design reference.
  int get designComparisonCount => scenarios
      .expand((s) => s.images)
      .where((image) => image.designComparison != null)
      .length;

  /// Captured variants whose design needs a look: an analysis verdict other
  /// than `pass`, or — without analysis — unequal or differently sized
  /// pixels.
  int get designDifferenceCount => scenarios
      .expand((s) => s.images)
      .where((image) => image.designComparison?.hasDifference ?? false)
      .length;

  /// Analysis verdict counts (`pass`, `fail`, `undetermined`) of the variants
  /// that carry a tolerance-based design analysis.
  Map<String, int> get designVerdicts {
    final counts = {'pass': 0, 'fail': 0, 'undetermined': 0};
    for (final image in scenarios.expand((s) => s.images)) {
      final verdict = image.designComparison?.analysis?.verdict;
      if (verdict != null) counts[verdict] = (counts[verdict] ?? 0) + 1;
    }
    return counts;
  }

  /// Finding counts over every analysis: `error`, `warning`, and `info`
  /// count toward verdicts; `known` are accepted known differences.
  Map<String, int> get designFindingCounts {
    final counts = {'error': 0, 'warning': 0, 'info': 0, 'known': 0};
    for (final image in scenarios.expand((s) => s.images)) {
      final analysis = image.designComparison?.analysis;
      if (analysis == null) continue;
      counts['error'] = counts['error']! + analysis.errors;
      counts['warning'] = counts['warning']! + analysis.warnings;
      counts['info'] = counts['info']! + analysis.infos;
      counts['known'] = counts['known']! + analysis.known;
    }
    return counts;
  }

  /// Counting findings by category over every analysis.
  Map<String, int> get designFindingCategories {
    final counts = <String, int>{};
    for (final image in scenarios.expand((s) => s.images)) {
      final analysis = image.designComparison?.analysis;
      if (analysis == null) continue;
      for (final MapEntry(:key, :value) in analysis.byCategory.entries) {
        counts[key] = (counts[key] ?? 0) + value;
      }
    }
    return counts;
  }

  /// Suite names in display order.
  List<String> get suites {
    final seen = <String>{};
    return [
      for (final scenario in scenarios)
        if (seen.add(scenario.suite)) scenario.suite,
    ];
  }
}

String _slug(String value) =>
    value.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '-');

String _scale(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : '$value';
