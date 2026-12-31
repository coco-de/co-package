import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:path/path.dart' as p;

import 'design_analysis.dart';
import 'design_markdown.dart';
import 'favicon.dart';
import 'html.dart';
import 'model.dart';
import 'scanner.dart';
import 'version_comparer.dart';
import 'version_report.dart';

/// Exit code for invalid arguments.
const int galleryUsageError = 64;

/// Exit code for unusable input data (bad manifests, missing images, or a
/// copied image that would overwrite a favicon file).
const int galleryDataError = 65;

ArgParser _parser() => ArgParser()
  ..addMultiOption(
    'input',
    abbr: 'i',
    valueHelp: 'dir',
    help: 'Source root with runs/ manifests and an images/ tree. Repeatable.',
  )
  ..addMultiOption(
    'baseline',
    valueHelp: 'version=dir',
    splitCommas: false,
    help:
        'Capture root of an earlier version to compare with, such as '
        'v1.2.0=build/previous. Repeat for more versions; repeat a version '
        'to merge several roots.',
  )
  ..addOption(
    'current-version',
    valueHelp: 'version',
    help: 'Name of the captured version in the version comparison.',
  )
  ..addOption(
    'output',
    abbr: 'o',
    valueHelp: 'dir',
    defaultsTo: 'build/golden-gallery',
    help: 'Directory that receives index.html and the favicon files.',
  )
  ..addOption('title', defaultsTo: 'Golden Gallery', help: 'Page title.')
  ..addOption(
    'plain-title',
    valueHelp: 'text',
    defaultsTo: '축 없는 이미지',
    help:
        'Heading of the section with images that have no device, theme, or '
        'locale, such as regression baselines.',
  )
  ..addOption(
    'asset-base-url',
    valueHelp: 'url',
    help:
        'Serve images from this http(s) URL plus their gallery path instead '
        'of from local files, for example a bucket prefix.',
  )
  ..addFlag(
    'copy-images',
    negatable: false,
    help: 'Copy the images next to index.html (self-contained output).',
  )
  ..addFlag(
    'noindex',
    negatable: false,
    help: 'Ask search engines not to index the page.',
  )
  ..addOption(
    'brand-color',
    valueHelp: '#RRGGBB',
    defaultsTo: '#5BE0C8',
    help: 'Accent color.',
  )
  ..addMultiOption(
    'meta',
    valueHelp: 'label=value',
    help: 'Header entry such as commit=abc1234. Repeatable.',
  )
  ..addMultiOption(
    'link',
    valueHelp: 'label=url',
    help: 'Header link: http(s) URL or relative report path. Repeatable.',
  )
  ..addOption(
    'summary',
    valueHelp: 'file',
    help:
        'Write a JSON summary (counts, failed images, design verdicts, and '
        'design findings) to this file.',
  )
  ..addOption(
    'design-report',
    valueHelp: 'file',
    help:
        'Write a Markdown report of the design findings, for AI agents and '
        'pull request comments.',
  )
  ..addOption(
    'version-report',
    valueHelp: 'file',
    help:
        'Write a Markdown report of what changed since each --baseline, for '
        'AI agents, pull request comments, and release notes.',
  )
  ..addFlag(
    'allow-missing',
    negatable: false,
    help: 'Build even when a manifest names an image that does not exist.',
  )
  ..addFlag('help', abbr: 'h', negatable: false, help: 'Show this help.');

/// Runs the `co_golden_gallery` command line and returns the exit code.
///
/// Only the `build` command exists:
/// `co_golden_gallery build --input build/co_golden --output site`.
Future<int> runGalleryCli(
  List<String> arguments, {
  StringSink? stdoutSink,
  StringSink? stderrSink,
}) async {
  final out = stdoutSink ?? stdout;
  final err = stderrSink ?? stderr;
  final parser = _parser();
  final ArgResults args;
  try {
    args = parser.parse(arguments);
  } on FormatException catch (error) {
    err.writeln('${error.message}\n\n${_usage(parser)}');
    return galleryUsageError;
  }
  if (args.flag('help')) {
    out.writeln(_usage(parser));
    return 0;
  }
  if (args.rest.length != 1 || args.rest.single != 'build') {
    err.writeln('Expected the "build" command.\n\n${_usage(parser)}');
    return galleryUsageError;
  }

  final inputs = args.multiOption('input');
  final baseUrl = args.option('asset-base-url');
  final copyImages = args.flag('copy-images');
  final brandColor = args.option('brand-color')!;
  final List<(String, String)> metadata;
  final List<(String, String)> links;
  final baselineRoots = <String, List<Directory>>{};
  try {
    if (inputs.isEmpty) {
      throw const FormatException('Pass at least one --input directory.');
    }
    if (baseUrl != null && copyImages) {
      throw const FormatException(
        'Use either --asset-base-url or --copy-images, not both.',
      );
    }
    if (baseUrl != null && !_isHttpUrl(baseUrl)) {
      throw FormatException(
        '--asset-base-url must be an http(s) URL: $baseUrl',
      );
    }
    if (!isGalleryColor(brandColor)) {
      throw FormatException('--brand-color must be #RRGGBB: $brandColor');
    }
    metadata = _pairs(args.multiOption('meta'), 'meta');
    links = _pairs(args.multiOption('link'), 'link');
    for (final (label, directory) in _pairs(
      args.multiOption('baseline'),
      'baseline',
    )) {
      if (label.trim().isEmpty || directory.isEmpty) {
        throw const FormatException('--baseline expects version=dir.');
      }
      (baselineRoots[label.trim()] ??= []).add(Directory(directory));
    }
    if (args.option('version-report') != null && baselineRoots.isEmpty) {
      throw const FormatException('--version-report needs a --baseline.');
    }
    for (final (label, url) in links) {
      if (!_isHttpUrl(url) && !_isReportPath(url)) {
        throw FormatException(
          '--link $label must point to an http(s) URL or a relative report path.',
        );
      }
    }
  } on FormatException catch (error) {
    err.writeln(error.message);
    return galleryUsageError;
  }

  GalleryScan scan;
  try {
    scan = scanGallerySources([for (final input in inputs) Directory(input)]);
  } on GallerySourceException catch (error) {
    err.writeln(error.message);
    return galleryDataError;
  }
  if (scan.missingImages.isNotEmpty && !args.flag('allow-missing')) {
    err.writeln(
      '${scan.missingImages.length} image(s) named by a manifest are '
      'missing:\n${scan.missingImages.map((path) => '  $path').join('\n')}',
    );
    return galleryDataError;
  }
  final output = Directory(args.option('output')!);
  var versionFiles = const <String, String>{};
  if (baselineRoots.isNotEmpty) {
    final reserved = [
      for (final path in scan.files.keys)
        if (p.posix.split(path).first.toLowerCase() == galleryVersionsDirectory)
          path,
    ];
    if (reserved.isNotEmpty) {
      err.writeln(
        '$galleryVersionsDirectory/ is reserved for version comparisons:\n'
        '${reserved.map((path) => '  $path').join('\n')}',
      );
      return galleryDataError;
    }
    try {
      final versions = compareGalleryVersions(scan, {
        for (final MapEntry(key: label, value: roots) in baselineRoots.entries)
          label: scanGallerySources(roots),
      }, writeDiff: (path, png) => _target(output, path).writeAsBytesSync(png));
      scan = versions.scan;
      versionFiles = versions.files;
    } on GallerySourceException catch (error) {
      err.writeln('--baseline: ${error.message}');
      return galleryDataError;
    }
  }
  if (copyImages) {
    // The favicon files sit next to index.html, where copied images land
    // too. Compare case-insensitively: the default macOS file system is.
    final favicons = {for (final icon in galleryFavicons) icon.fileName};
    final clashes = [
      for (final path in scan.files.keys)
        if (favicons.contains(p.posix.normalize(path).toLowerCase())) path,
    ];
    if (clashes.isNotEmpty) {
      err.writeln(
        '${clashes.length} image(s) would overwrite a favicon file next to '
        'index.html:\n${clashes.map((path) => '  $path').join('\n')}',
      );
      return galleryDataError;
    }
  }

  output.createSync(recursive: true);
  final base = baseUrl == null
      ? null
      : (baseUrl.endsWith('/') ? baseUrl : '$baseUrl/');
  final generated = {
    for (final scenario in scan.catalog.scenarios)
      for (final image in scenario.images)
        for (final version in image.versions.values) ?version.diff,
  };
  String imageUrl(GalleryImage image) {
    final encoded = image.path.split('/').map(Uri.encodeComponent).join('/');
    // Difference images and, unless local files are linked in place, earlier
    // captures sit next to the page: --asset-base-url only covers this run.
    final previous = versionFiles[image.path];
    if (previous == null) {
      if (generated.contains(image.path)) return encoded;
      if (base != null) return '$base$encoded';
    }
    if (copyImages || base != null) {
      return encoded;
    }
    final source = previous ?? scan.files[image.path];
    if (source == null) {
      return encoded;
    }
    return p.posix
        .joinAll(p.split(p.relative(source, from: output.path)))
        .split('/')
        .map(Uri.encodeComponent)
        .join('/');
  }

  final html = await renderGalleryHtml(
    scan.catalog,
    GalleryPageOptions(
      title: args.option('title')!,
      brandColor: brandColor,
      noindex: args.flag('noindex'),
      metadata: metadata,
      links: links,
      plainTitle: args.option('plain-title')!,
      currentVersion: args.option('current-version'),
    ),
    imageUrl: imageUrl,
  );
  File(p.join(output.path, 'index.html')).writeAsStringSync(html);
  // Written in every mode: the page links them relatively.
  for (final icon in galleryFavicons) {
    File(p.join(output.path, icon.fileName)).writeAsBytesSync(icon.bytes);
  }

  for (final MapEntry(key: path, value: source) in {
    if (copyImages) ...scan.files,
    if (copyImages || base != null) ...versionFiles,
  }.entries) {
    File(source).copySync(_target(output, path).path);
  }

  final summaryPath = args.option('summary');
  if (summaryPath != null) {
    final summary = File(summaryPath);
    summary.parent.createSync(recursive: true);
    summary.writeAsStringSync(
      const JsonEncoder.withIndent('  ')
          .convert(_summary(scan, args.option('current-version'))),
    );
  }

  final designReportPath = args.option('design-report');
  if (designReportPath != null) {
    final report = File(designReportPath);
    report.parent.createSync(recursive: true);
    report.writeAsStringSync(
      renderGalleryDesignReport(
        scan.catalog,
        title: '${args.option('title')!} — 디자인 차이 리포트',
      ),
    );
  }

  final versionReportPath = args.option('version-report');
  if (versionReportPath != null) {
    File(versionReportPath)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(
        renderGalleryVersionReport(
          scan.catalog,
          title: '${args.option('title')!} — 버전 변경 리포트',
          currentVersion: args.option('current-version'),
        ),
      );
  }

  final catalog = scan.catalog;
  for (final baseline in catalog.baselines) {
    out.writeln(
      'co_golden_gallery: ${catalog.versionChangeCount(baseline)} changed '
      'since ${baseline.label}',
    );
  }
  out.writeln(
    'co_golden_gallery: ${catalog.scenarios.length} scenarios, '
    '${catalog.imageCount} images, ${catalog.failedCount} failed → '
    '${p.join(output.path, 'index.html')}',
  );
  return 0;
}

File _target(Directory output, String path) =>
    File(p.join(output.path, p.joinAll(path.split('/'))))
      ..parent.createSync(recursive: true);

Map<String, Object?> _summary(GalleryScan scan, String? currentVersion) {
  final catalog = scan.catalog;
  return {
    'scenarios': catalog.scenarios.length,
    'images': catalog.imageCount,
    'failed': catalog.failedCount,
    if (catalog.baselines.isNotEmpty)
      'versionComparisons': galleryVersionSummary(
        catalog,
        currentVersion: currentVersion,
      ),
    'designComparisons': catalog.designComparisonCount,
    'designVerdicts': catalog.designVerdicts,
    'designFindingCounts': catalog.designFindingCounts,
    'designDifferences': [
      for (final scenario in catalog.scenarios)
        for (final image in scenario.images)
          // With an analysis the tolerant verdict decides; anti-aliasing
          // alone always makes the exact status `different`.
          if (image.designComparison case final design?
              when design.hasDifference)
            {
              'suite': scenario.suite,
              'scenario': scenario.name,
              'variant': image.label,
              'status': design.status,
              'differenceRatio': design.differenceRatio,
              'reference': design.reference,
              'sourceUrl': design.sourceUrl,
              if (design.analysis case final analysis?)
                'analysis': {
                  'verdict': analysis.verdict,
                  'pixelStatus': analysis.pixelStatus,
                  'report': analysis.report,
                  'diff': analysis.diff,
                  'ratio': analysis.ratio,
                  'largestRegion': analysis.largestRegion,
                  'regionCount': analysis.regionCount,
                  'findings': {
                    'error': analysis.errors,
                    'warning': analysis.warnings,
                    'info': analysis.infos,
                    'known': analysis.known,
                  },
                  'byCategory': analysis.byCategory,
                  if (analysis.details?.reasons case final reasons?
                      when reasons.isNotEmpty)
                    'reasons': reasons,
                },
            },
    ],
    'designFindings': [
      for (final scenario in catalog.scenarios)
        for (final image in scenario.images)
          if (image.designComparison?.analysis case final analysis?)
            for (final finding
                in analysis.details?.findings ?? const <GalleryDesignFinding>[])
              {
                'suite': scenario.suite,
                'scenario': scenario.name,
                'variant': image.label,
                'report': analysis.report,
                ...finding.toSummaryJson(),
              },
    ],
    'missingImages': scan.missingImages,
    'failedImages': [
      for (final scenario in catalog.scenarios)
        for (final image in scenario.images)
          if (image.status == GalleryStatus.failed)
            {
              'suite': scenario.suite,
              'scenario': scenario.name,
              'variant': image.label,
              'overflowCount': image.overflowCount,
              'errors': image.errors,
            },
    ],
  };
}

List<(String, String)> _pairs(List<String> values, String option) => [
  for (final value in values)
    switch (value.indexOf('=')) {
      <= 0 => throw FormatException('--$option expects label=value: $value'),
      final at => (value.substring(0, at), value.substring(at + 1)),
    },
];

bool _isHttpUrl(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.host.isNotEmpty;
}

bool _isReportPath(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      !uri.hasScheme &&
      !uri.hasAuthority &&
      uri.path.isNotEmpty &&
      !uri.path.startsWith('/') &&
      !value.contains('\\') &&
      uri.pathSegments.every((s) => s != '..' && !s.contains('\\'));
}

String _usage(ArgParser parser) =>
    'Usage: co_golden_gallery build --input <dir> [options]\n\n'
    '${parser.usage}';
