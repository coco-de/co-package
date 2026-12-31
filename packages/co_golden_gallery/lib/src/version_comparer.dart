import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import 'model.dart';
import 'scanner.dart';
import 'version_comparison.dart';

/// Gallery directory of the images a version comparison adds.
const String galleryVersionsDirectory = 'versions';

const int _regionLimit = 20;
const int _cellSize = 8;

/// Result of [compareGalleryVersions].
@immutable
final class GalleryVersionScan {
  /// Creates a result.
  const GalleryVersionScan({required this.scan, required this.files});

  /// The current scan with version comparisons attached to its catalog.
  final GalleryScan scan;

  /// Earlier images the page shows, keyed by gallery path.
  final Map<String, String> files;
}

/// Compares [current] with earlier captures, keyed by version label.
///
/// Variants are matched by gallery path, then by suite, scenario, and file
/// name, so a tree of plain PNGs can stand in for a run with manifests.
/// Images are equal when every decoded RGBA pixel is. [writeDiff] receives
/// each difference image as PNG bytes with its gallery path.
///
/// Throws a [GallerySourceException] when an image that has to be compared
/// cannot be decoded.
GalleryVersionScan compareGalleryVersions(
  GalleryScan current,
  Map<String, GalleryScan> baselines, {
  required void Function(String path, Uint8List png) writeDiff,
}) {
  final files = <String, String>{};
  final comparisons = <GalleryImage, Map<String, GalleryVersionComparison>>{};
  final results = <GalleryBaseline>[];

  for (final (index, MapEntry(key: label, value: earlier))
      in baselines.entries.indexed) {
    final slug = label
        .toLowerCase()
        .replaceAll(RegExp('[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    // The number keeps labels apart that share a slug.
    final directory =
        '$galleryVersionsDirectory/${index + 1}${slug.isEmpty ? '' : '-$slug'}';

    String publish(String path) {
      final target = '$directory/$path';
      files[target] = earlier.files[path]!;
      return target;
    }

    final byPath = <String, GalleryImage>{};
    final byName = <String, GalleryImage>{};
    for (final scenario in earlier.catalog.scenarios) {
      for (final image in scenario.images) {
        if (image.path.isNotEmpty) byPath[image.path] = image;
        byName[_key(scenario, image)] = image;
      }
    }
    final matched = Set<GalleryImage>.identity();
    for (final scenario in current.catalog.scenarios) {
      for (final image in scenario.images) {
        final previous = byPath[image.path] ?? byName[_key(scenario, image)];
        if (previous != null) matched.add(previous);
        (comparisons[image] ??= {})[label] = previous == null
            ? const GalleryVersionComparison(status: GalleryVersionStatus.added)
            : _compare(
                image,
                previous,
                current,
                earlier,
                publish: publish,
                directory: directory,
                writeDiff: writeDiff,
              );
      }
    }
    results.add(
      GalleryBaseline(
        label: label,
        removed: [
          for (final scenario in earlier.catalog.scenarios)
            if (scenario.images.any((image) => !matched.contains(image)))
              GalleryScenario(
                suite: scenario.suite,
                name: scenario.name,
                description: scenario.description,
                images: [
                  for (final image in scenario.images)
                    if (!matched.contains(image))
                      GalleryImage(
                        name: image.name,
                        path: earlier.files.containsKey(image.path)
                            ? publish(image.path)
                            : '',
                        device: image.device,
                        theme: image.theme,
                        locale: image.locale,
                        textScale: image.textScale,
                        platform: image.platform,
                        width: image.width,
                        height: image.height,
                      ),
                ],
              ),
        ],
      ),
    );
  }

  return GalleryVersionScan(
    files: files,
    scan: GalleryScan(
      files: current.files,
      missingImages: current.missingImages,
      catalog: GalleryCatalog([
        for (final scenario in current.catalog.scenarios)
          scenario.withImages([
            for (final image in scenario.images)
              image.withVersions(comparisons[image] ?? const {}),
          ]),
      ], baselines: results),
    ),
  );
}

String _key(GalleryScenario scenario, GalleryImage image) =>
    '${scenario.suite}\u0000${scenario.name}\u0000${image.name}';

GalleryVersionComparison _compare(
  GalleryImage image,
  GalleryImage previous,
  GalleryScan current,
  GalleryScan earlier, {
  required String Function(String path) publish,
  required String directory,
  required void Function(String path, Uint8List png) writeDiff,
}) {
  final before = previous.designComparison;
  final after = image.designComparison;
  final trend = before == null || after == null
      ? null
      : switch ((before.hasDifference, after.hasDifference)) {
          (false, true) => GalleryDesignTrend.regressed,
          (true, false) => GalleryDesignTrend.resolved,
          (true, true) => GalleryDesignTrend.stillDifferent,
          (false, false) => GalleryDesignTrend.stillMatched,
        };
  bool? referenceChanged;
  if (before != null && after != null) {
    final old = earlier.files[before.reference];
    final now = current.files[after.reference];
    if (old != null && now != null) {
      referenceChanged = !_PixelResult.of(old, now).isEqual;
    }
  }

  GalleryVersionComparison result(
    GalleryVersionStatus status, {
    String? path,
    String? diff,
    _PixelResult? pixels,
  }) => GalleryVersionComparison(
    status: status,
    image: path,
    diff: diff,
    width: pixels?.oldWidth ?? previous.width,
    height: pixels?.oldHeight ?? previous.height,
    currentWidth: pixels?.width ?? image.width,
    currentHeight: pixels?.height ?? image.height,
    differentPixels: pixels?.different,
    totalPixels: pixels?.total,
    regions: pixels?.regions.take(_regionLimit).toList() ?? const [],
    regionCount: pixels?.regions.length ?? 0,
    previousStatus: previous.status,
    designTrend: trend,
    previousDesignStatus: before?.designStatus,
    designReferenceChanged: referenceChanged,
  );

  final old = earlier.files[previous.path];
  final now = current.files[image.path];
  if (old == null || now == null) {
    return result(
      GalleryVersionStatus.undetermined,
      path: old == null ? null : publish(previous.path),
    );
  }
  final pixels = _PixelResult.of(old, now, details: true);
  if (pixels.isEqual) {
    return result(
      GalleryVersionStatus.unchanged,
      path: image.path,
      pixels: pixels,
    );
  }
  final path = publish(previous.path);
  final map = pixels.map;
  if (map == null) {
    return result(GalleryVersionStatus.sizeChanged, path: path, pixels: pixels);
  }
  final diff =
      '$directory/diff/${image.path}'
      '${p.posix.extension(image.path).toLowerCase() == '.png' ? '' : '.png'}';
  writeDiff(diff, img.encodePng(map));
  return result(
    GalleryVersionStatus.changed,
    path: path,
    diff: diff,
    pixels: pixels,
  );
}

final class _PixelResult {
  const _PixelResult({
    this.oldWidth,
    this.oldHeight,
    this.width,
    this.height,
    this.different,
    this.total,
    this.map,
    this.regions = const [],
  });

  /// Compares two image files. The difference map and its regions are built
  /// only with [details].
  factory _PixelResult.of(String old, String now, {bool details = false}) {
    final oldBytes = File(old).readAsBytesSync();
    final newBytes = File(now).readAsBytesSync();
    // Captures from one renderer are usually byte-identical: skip decoding.
    if (_sameBytes(oldBytes, newBytes)) return const _PixelResult(different: 0);

    final a = _decode(old, oldBytes);
    final b = _decode(now, newBytes);
    if (a.width != b.width || a.height != b.height) {
      return _PixelResult(
        oldWidth: a.width,
        oldHeight: a.height,
        width: b.width,
        height: b.height,
      );
    }
    final width = a.width;
    final height = a.height;
    final pa = a.getBytes(order: img.ChannelOrder.rgba);
    final pb = b.getBytes(order: img.ChannelOrder.rgba);
    final out = details ? Uint8List(width * height * 4) : null;
    final cells = <int, _Box>{};
    final columns = (width + _cellSize - 1) ~/ _cellSize;
    var different = 0;
    for (var i = 0, pixel = 0; i < pa.length; i += 4, pixel++) {
      final same =
          pa[i] == pb[i] &&
          pa[i + 1] == pb[i + 1] &&
          pa[i + 2] == pb[i + 2] &&
          pa[i + 3] == pb[i + 3];
      if (!same) different++;
      if (out == null) continue;
      out[i + 3] = 255;
      if (same) {
        // The current screen in faint gray keeps the change in context.
        final alpha = pb[i + 3];
        final luma = (pb[i] * 299 + pb[i + 1] * 587 + pb[i + 2] * 114) ~/ 1000;
        final shade = 255 - (255 - luma) * alpha ~/ 1020;
        out[i] = out[i + 1] = out[i + 2] = shade;
      } else {
        out[i] = 255;
        out[i + 2] = 255;
        final x = pixel % width;
        final y = pixel ~/ width;
        (cells[(y ~/ _cellSize) * columns + x ~/ _cellSize] ??= _Box(
          x,
          y,
        )).add(x, y);
      }
    }
    return _PixelResult(
      oldWidth: width,
      oldHeight: height,
      width: width,
      height: height,
      different: different,
      total: width * height,
      map: out == null
          ? null
          : img.Image.fromBytes(
              width: width,
              height: height,
              bytes: out.buffer,
              numChannels: 4,
            ),
      regions: _regions(cells, columns),
    );
  }

  final int? oldWidth;
  final int? oldHeight;
  final int? width;
  final int? height;
  final int? different;
  final int? total;
  final img.Image? map;
  final List<GalleryChangedRegion> regions;

  bool get isEqual => different == 0;
}

bool _sameBytes(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

img.Image _decode(String path, Uint8List bytes) {
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } on Object {
    // Decoders throw several error types for truncated files.
    decoded = null;
  }
  if (decoded == null) {
    throw GallerySourceException('Cannot decode image $path.');
  }
  return decoded.convert(format: img.Format.uint8, numChannels: 4);
}

/// Joins changed cells that touch, including diagonally.
List<GalleryChangedRegion> _regions(Map<int, _Box> cells, int columns) {
  final open = cells.keys.toSet();
  final regions = <GalleryChangedRegion>[];
  while (open.isNotEmpty) {
    final start = open.first;
    open.remove(start);
    final stack = [start];
    final box = cells[start]!;
    while (stack.isNotEmpty) {
      final cell = stack.removeLast();
      if (cell != start) box.merge(cells[cell]!);
      final column = cell % columns;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          if (column + dx < 0 || column + dx >= columns) continue;
          final next = cell + dy * columns + dx;
          if (open.remove(next)) stack.add(next);
        }
      }
    }
    regions.add((
      x: box.left,
      y: box.top,
      width: box.right - box.left + 1,
      height: box.bottom - box.top + 1,
      pixels: box.pixels,
    ));
  }
  return regions..sort((a, b) {
    final size = b.pixels.compareTo(a.pixels);
    if (size != 0) return size;
    final top = a.y.compareTo(b.y);
    return top != 0 ? top : a.x.compareTo(b.x);
  });
}

final class _Box {
  _Box(this.left, this.top) : right = left, bottom = top;

  int left;
  int top;
  int right;
  int bottom;
  int pixels = 0;

  void add(int x, int y) {
    left = math.min(left, x);
    top = math.min(top, y);
    right = math.max(right, x);
    bottom = math.max(bottom, y);
    pixels++;
  }

  void merge(_Box other) {
    left = math.min(left, other.left);
    top = math.min(top, other.top);
    right = math.max(right, other.right);
    bottom = math.max(bottom, other.bottom);
    pixels += other.pixels;
  }
}
