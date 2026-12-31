import 'dart:convert';
import 'dart:io';

import 'package:co_golden_gallery/co_golden_gallery.dart';
import 'package:co_golden_gallery/src/features/gallery/application/gallery_cubit.dart';
import 'package:co_golden_gallery/src/features/gallery/data/gallery_page_data.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'fixture.dart';

/// A white PNG with [marks] painted red.
void paint(
  Directory root,
  String path, {
  int width = 40,
  int height = 40,
  List<(int, int)> marks = const [],
}) {
  final image = img.Image(width: width, height: height, numChannels: 4)
    ..clear(img.ColorRgba8(255, 255, 255, 255));
  for (final (x, y) in marks) {
    image.setPixelRgba(x, y, 255, 0, 0, 255);
  }
  File(p.join(root.path, path))
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(img.encodePng(image));
}

String shot(String stem) => 'images/auth/login/$stem.png';

Map<String, Object?> design({required bool matches}) => {
  'reference': 'references/auth/login/ko.png',
  'label': 'Figma',
  'status': matches ? 'matched' : 'different',
  'referenceWidth': 40,
  'referenceHeight': 40,
  'renderWidth': 40,
  'renderHeight': 40,
  'diff': 'differences/auth/login/ko.png',
  'differentPixels': matches ? 0 : 16,
  'totalPixels': 1600,
  'differenceRatio': matches ? 0 : 0.01,
};

void main() {
  late Directory work;
  late Directory current;
  late Directory previous;
  late Directory output;

  Directory folder(String name) =>
      Directory(p.join(work.path, name))..createSync();

  void write(
    Directory root,
    List<String> stems, {
    Map<String, Object?>? comparison,
  }) => writeManifest(
    root,
    suite: 'auth',
    scenario: 'login',
    results: [
      for (final stem in stems)
        {
          ...result(
            stem: stem,
            theme: 'light',
            locale: stem,
            image: shot(stem),
          ),
          if (stem == 'ko') 'designComparison': ?comparison,
        },
    ],
  );

  setUp(() {
    work = Directory.systemTemp.createTempSync('co_golden_versions_');
    current = folder('current');
    previous = folder('previous');
    output = folder('site');

    // ko changed, en is equal, ja grew, fr is new, de was removed.
    paint(current, shot('ko'), marks: [(1, 1), (2, 2), (30, 30)]);
    paint(current, shot('en'));
    paint(current, shot('ja'), height: 50);
    paint(current, shot('fr'));
    write(current, ['ko', 'en', 'ja', 'fr']);
    for (final stem in ['ko', 'en', 'ja', 'de']) {
      paint(previous, shot(stem));
    }
    write(previous, ['ko', 'en', 'ja', 'de']);
  });
  tearDown(() => work.deleteSync(recursive: true));

  GalleryCatalog compare() =>
      compareGalleryVersions(scanGallerySources([current]), {
        'v1': scanGallerySources([previous]),
      }, writeDiff: (_, _) {}).scan.catalog;

  Map<String, GalleryVersionComparison> byStem(GalleryCatalog catalog) => {
    for (final image in catalog.scenarios.expand((s) => s.images))
      image.name: image.versions['v1']!,
  };

  Future<(int, String)> run(List<String> arguments) async {
    final err = StringBuffer();
    final code = await runGalleryCli(
      ['build', '-i', current.path, '-o', output.path, ...arguments],
      stdoutSink: StringBuffer(),
      stderrSink: err,
    );
    return (code, err.toString());
  }

  List<Map<String, Object?>> previews() => (jsonDecode(
    RegExp(r'id="gallery-data">(.*?)</script>', dotAll: true)
        .firstMatch(File(p.join(output.path, 'index.html')).readAsStringSync())!
        .group(1)!,
  ) as List).cast<Map<String, Object?>>();

  test('classifies every variant and locates the changed pixels', () {
    final catalog = compare();
    final versions = byStem(catalog);

    expect(versions['en']!.status, GalleryVersionStatus.unchanged);
    expect(versions['en']!.hasChange, isFalse);
    expect(versions['ja']!.status, GalleryVersionStatus.sizeChanged);
    expect(versions['ja']!.differenceRatio, isNull);
    expect(versions['fr']!.status, GalleryVersionStatus.added);
    final ko = versions['ko']!;
    expect(ko.status, GalleryVersionStatus.changed);
    expect(ko.differentPixels, 3);
    expect(ko.differenceRatio, 3 / 1600);
    expect(ko.regions, [
      (x: 1, y: 1, width: 2, height: 2, pixels: 2),
      (x: 30, y: 30, width: 1, height: 1, pixels: 1),
    ]);
    final baseline = catalog.baselines.single;
    expect(baseline.removed.single.images.single.name, 'de');
    expect(catalog.versionChangeCount(baseline), 4);
  });

  test('ignores a different PNG encoding of equal pixels', () {
    final file = File(p.join(previous.path, shot('en')));
    final image = img.decodePng(file.readAsBytesSync())!;
    file.writeAsBytesSync(img.encodePng(image, level: 0));

    expect(byStem(compare())['en']!.status, GalleryVersionStatus.unchanged);
  });

  test('matches plain PNGs of a version without manifests', () {
    Directory(p.join(previous.path, 'runs')).deleteSync(recursive: true);

    final versions = byStem(compare());
    expect(versions['ko']!.status, GalleryVersionStatus.changed);
    expect(versions['en']!.status, GalleryVersionStatus.unchanged);
  });

  test('does not call a missing capture removed or unchanged', () {
    File(p.join(current.path, shot('ko'))).deleteSync();

    final catalog = compare();
    expect(byStem(catalog)['ko']!.status, GalleryVersionStatus.undetermined);
    expect(catalog.baselines.single.removedCount, 1);
  });

  group('design', () {
    void compareDesign({
      required bool before,
      required bool after,
      bool redesigned = false,
    }) {
      for (final root in [current, previous]) {
        paint(root, 'references/auth/login/ko.png');
        paint(root, 'differences/auth/login/ko.png');
      }
      if (redesigned) {
        paint(current, 'references/auth/login/ko.png', marks: [(5, 5)]);
      }
      write(current, ['ko'], comparison: design(matches: after));
      write(previous, ['ko'], comparison: design(matches: before));
    }

    test('reports a render that newly disagrees', () {
      compareDesign(before: true, after: false);
      final version = byStem(compare())['ko']!;
      expect(version.designTrend, GalleryDesignTrend.regressed);
      expect(version.previousDesignStatus, 'matched');
      expect(version.designReferenceChanged, isFalse);
    });

    test('flags an updated design although the render is unchanged', () {
      paint(current, shot('ko'));
      compareDesign(before: true, after: false, redesigned: true);
      final version = byStem(compare())['ko']!;
      expect(version.status, GalleryVersionStatus.unchanged);
      expect(version.designReferenceChanged, isTrue);
      expect(version.hasChange, isTrue);
    });

    test('puts newly disagreeing screens first in the report', () {
      compareDesign(before: true, after: false);
      final report = renderGalleryVersionReport(
        compare(),
        currentVersion: 'v2',
      );
      expect(report, contains('## v1 → v2'));
      expect(
        report.indexOf('### 디자인과 새로 어긋난 화면 1건'),
        lessThan(report.indexOf('### 크기 변경 화면 1건')),
      );
      expect(report, contains('이전 일치 → 현재 불일치'));
      expect(report, isNot(contains('### 변경 화면')));
    });
  });

  test('writes the summary, report, and images for a copied page', () async {
    final summary = p.join(work.path, 'summary.json');
    final report = p.join(work.path, 'versions.md');
    final (code, err) = await run([
      '--copy-images',
      '--baseline',
      'v1.2.0=${previous.path}',
      '--current-version',
      'v1.3.0',
      '--summary',
      summary,
      '--version-report',
      report,
    ]);
    expect(code, 0, reason: err);

    final comparison =
        ((jsonDecode(File(summary).readAsStringSync())
                        as Map)['versionComparisons']
                    as List)
                .single
            as Map;
    expect(comparison['baseline'], 'v1.2.0');
    expect(comparison['current'], 'v1.3.0');
    expect(comparison['counts'], {
      'unchanged': 1,
      'changed': 1,
      'sizeChanged': 1,
      'added': 1,
      'removed': 1,
      'undetermined': 0,
    });
    expect(
      [for (final change in comparison['changes'] as List) change['status']],
      ['changed', 'sizeChanged', 'added', 'removed'],
    );
    expect(File(report).readAsStringSync(), contains('v1.2.0 → v1.3.0'));

    final items = previews();
    final ko = (items.first['versions']! as Map)['v1.2.0'] as Map;
    expect(ko['reference'], 'versions/1-v1-2-0/${shot('ko')}');
    expect(ko['diff'], 'versions/1-v1-2-0/diff/${shot('ko')}');
    for (final key in ['reference', 'diff']) {
      final file = File(p.join(output.path, ko[key] as String));
      expect(img.decodePng(file.readAsBytesSync())!.width, 40);
    }
    // An unchanged screen is not published twice.
    final en = (items[1]['versions']! as Map)['v1.2.0'] as Map;
    expect(en['reference'], shot('en'));
    expect(
      File(p.join(output.path, 'versions/1-v1-2-0', shot('en'))).existsSync(),
      isFalse,
    );
    expect(items.last['src'], 'versions/1-v1-2-0/${shot('de')}');

    final html = File(p.join(output.path, 'index.html')).readAsStringSync();
    expect(html, contains('id="f-changed"'));
    expect(html, contains('v1.2.0에만 있는 화면'));
  });

  test('keeps earlier images beside the page with --asset-base-url', () async {
    final (code, _) = await run([
      '--asset-base-url',
      'https://cdn.example/run',
      '--baseline',
      'v1=${previous.path}',
    ]);
    expect(code, 0);
    final item = previews().first;
    final version = (item['versions']! as Map)['v1'] as Map;
    expect(item['src'], 'https://cdn.example/run/${shot('ko')}');
    for (final key in ['reference', 'diff']) {
      expect(version[key], startsWith('versions/1-v1/'));
      expect(
        File(p.join(output.path, version[key] as String)).existsSync(),
        isTrue,
      );
    }
  });

  test('compares with several versions', () async {
    final older = folder('older');
    paint(older, shot('ko'), marks: [(1, 1), (2, 2), (30, 30)]);
    final (code, _) = await run([
      '--baseline',
      'v2=${previous.path}',
      '--baseline',
      'v1=${older.path}',
    ]);
    expect(code, 0);
    final versions = previews().first['versions']! as Map;
    expect((versions['v2'] as Map)['version'], 'changed');
    expect((versions['v1'] as Map)['version'], 'unchanged');
  });

  test('restores versions in the browser and filters by them', () {
    final catalog = compare();
    final indices = <GalleryImage, int>{};
    final json = jsonDecode(
      jsonEncode(
        GalleryPageData(
          catalog: catalog,
          title: 'Gallery',
          plainTitle: 'Plain',
          metadata: const [],
          links: const [],
          generatedAt: DateTime.utc(2026),
          imageUrl: (image) => image.path,
          imageIndices: indices,
          previews: const [],
        ).toJson(),
      ),
    ) as JsonObject;
    final restored = GalleryPageData.fromJson(json, const []).catalog;
    expect(restored.baselines.single.removedCount, 1);

    final cubit = GalleryCubit(baseline: 'v1')..update(changedOnly: true);
    final images = restored.scenarios.single.images;
    expect(
      [
        for (final image in images)
          if (matchesStatus(cubit.stateValue, image)) image.name,
      ],
      ['ko', 'ja', 'fr'],
    );
  });

  test('rejects unusable baselines', () async {
    expect((await run(['--baseline', previous.path])).$1, galleryUsageError);
    expect((await run(['--version-report', 'x.md'])).$1, galleryUsageError);
    expect(
      (await run(['--baseline', 'v1=${work.path}/nope'])).$1,
      galleryDataError,
    );
    File(p.join(previous.path, shot('ko'))).writeAsStringSync('broken');
    final (code, err) = await run(['--baseline', 'v1=${previous.path}']);
    expect(code, galleryDataError);
    expect(err, contains('Cannot decode image'));
  });
}
