import 'package:meta/meta.dart';

import 'model.dart';

/// Outcome of comparing one variant with an earlier version's capture.
enum GalleryVersionStatus {
  /// Every decoded RGBA pixel is equal.
  unchanged('변경 없음'),

  /// Same size, but at least one pixel differs.
  changed('변경'),

  /// The image dimensions differ, so no pixel ratio exists.
  sizeChanged('크기 변경'),

  /// The earlier version has no such variant.
  added('신규'),

  /// Only the earlier version has the variant.
  removed('삭제'),

  /// Both versions list the variant, but one of the images is missing.
  undetermined('판정 불가');

  const GalleryVersionStatus(this.label);

  /// Korean label shown in the gallery and the Markdown report.
  final String label;
}

/// How agreement with the design reference moved between two versions.
enum GalleryDesignTrend {
  /// Agreed before, differs now.
  regressed('디자인 어긋남 발생'),

  /// Differed before, agrees now.
  resolved('디자인 차이 해소'),

  /// Differs in both versions.
  stillDifferent('디자인 차이 유지'),

  /// Agrees in both versions.
  stillMatched('디자인 일치 유지');

  const GalleryDesignTrend(this.label);

  /// Korean label shown in the gallery and the Markdown report.
  final String label;
}

/// Bounds of a connected group of changed pixels, in image pixels.
typedef GalleryChangedRegion = ({
  int x,
  int y,
  int width,
  int height,
  int pixels,
});

/// One variant compared with the same variant of an earlier version.
@immutable
final class GalleryVersionComparison {
  /// Creates a comparison result.
  const GalleryVersionComparison({
    required this.status,
    this.image,
    this.diff,
    this.width,
    this.height,
    this.currentWidth,
    this.currentHeight,
    this.differentPixels,
    this.totalPixels,
    this.regions = const [],
    this.regionCount = 0,
    this.previousStatus = GalleryStatus.unknown,
    this.designTrend,
    this.previousDesignStatus,
    this.designReferenceChanged,
  });

  /// What happened to the variant.
  final GalleryVersionStatus status;

  /// Gallery path of the earlier image. For an unchanged variant this is the
  /// current image, so the earlier one need not be published again.
  final String? image;

  /// Gallery path of the pixel difference image, for [status] `changed`.
  final String? diff;

  /// Pixel width of the earlier image.
  final int? width;

  /// Pixel height of the earlier image.
  final int? height;

  /// Pixel width of the current image.
  final int? currentWidth;

  /// Pixel height of the current image.
  final int? currentHeight;

  /// Unequal pixels; absent when the images cannot be compared.
  final int? differentPixels;

  /// Compared pixels; absent when the images cannot be compared.
  final int? totalPixels;

  /// Largest changed regions, largest first.
  final List<GalleryChangedRegion> regions;

  /// All changed regions, including those beyond [regions].
  final int regionCount;

  /// Capture outcome of the variant in the earlier version.
  final GalleryStatus previousStatus;

  /// Movement of the design agreement, when both versions recorded one.
  final GalleryDesignTrend? designTrend;

  /// Design status the earlier version recorded.
  final String? previousDesignStatus;

  /// Whether the design reference itself changed; null when either
  /// reference image is unavailable.
  final bool? designReferenceChanged;

  /// Unequal fraction in [0, 1]; absent when the images cannot be compared.
  double? get differenceRatio => status == GalleryVersionStatus.unchanged
      ? 0
      : totalPixels == null
      ? null
      : differentPixels! / totalPixels!;

  /// Whether a reviewer should look: the render changed, or its agreement
  /// with the design did (the design can change while the render does not).
  bool get hasChange =>
      status != GalleryVersionStatus.unchanged ||
      designTrend == GalleryDesignTrend.regressed ||
      designTrend == GalleryDesignTrend.resolved ||
      designReferenceChanged == true;

  /// Whether both images can be opened next to each other.
  bool get isViewable =>
      image != null &&
      width != null &&
      height != null &&
      currentWidth != null &&
      currentHeight != null;

  /// Short label for thumbnails and lists.
  String get summary {
    final ratio = differenceRatio;
    if (status != GalleryVersionStatus.changed || ratio == null) {
      return status.label;
    }
    final percent = ratio * 100;
    return '${status.label} '
        '${percent < .001 ? '<0.001' : percent.toStringAsFixed(3)}%';
  }
}

/// An earlier version the gallery was compared with.
@immutable
final class GalleryBaseline {
  /// Creates a baseline.
  const GalleryBaseline({required this.label, this.removed = const []});

  /// Version name, such as `v1.2.0`.
  final String label;

  /// Variants that only the earlier version has, grouped by scenario.
  final List<GalleryScenario> removed;

  /// Number of images in [removed].
  int get removedCount =>
      removed.fold(0, (sum, scenario) => sum + scenario.images.length);
}
