import 'dart:convert';
import 'dart:io' show gzip;

import 'package:coui_web/coui_web.dart';
import 'package:jaspr/server.dart' as jaspr;

import 'features/gallery/data/gallery_page_data.dart';
import 'features/gallery/presentation/gallery_app.dart';
import 'favicon.dart';
import 'model.dart';
import 'gallery_assets.g.dart';

/// Resolves the `src` of an image in the rendered page.
typedef GalleryImageUrl = String Function(GalleryImage image);

/// Page-level settings of a rendered gallery.
@immutable
final class GalleryPageOptions {
  /// Creates page options. [brandColor] must be a `#RRGGBB` color.
  GalleryPageOptions({
    this.title = 'Golden Gallery',
    this.brandColor = '#5BE0C8',
    this.noindex = false,
    this.metadata = const [],
    this.links = const [],
    this.plainTitle = '축 없는 이미지',
    this.currentVersion,
    DateTime? generatedAt,
  }) : generatedAt = (generatedAt ?? DateTime.now()).toUtc() {
    if (!isGalleryColor(brandColor)) {
      throw ArgumentError.value(brandColor, 'brandColor', 'must be #RRGGBB');
    }
  }

  /// Page title and heading.
  final String title;

  /// Accent color as `#RRGGBB`.
  final String brandColor;

  /// Adds `<meta name="robots" content="noindex, nofollow">`.
  final bool noindex;

  /// Label and value pairs shown in the header, such as the commit.
  final List<(String, String)> metadata;

  /// Label and URL pairs linked from the header.
  final List<(String, String)> links;

  /// Build time shown in the header.
  final DateTime generatedAt;

  /// Heading of the section that holds images without device, theme, or
  /// locale, such as regression baselines.
  final String plainTitle;

  /// Name of the captured version, shown next to the compared versions.
  final String? currentVersion;
}

/// Whether [value] is a `#RRGGBB` color.
bool isGalleryColor(String value) =>
    RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value);

/// Escapes [value] for HTML text and double- or single-quoted attributes.
String escapeGalleryHtml(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

/// Renders a standalone gallery with Jaspr and CoUI Web components.
///
/// CSS and script stay inline. The CLI writes the cocode favicon files in
/// [galleryFavicons] beside the page. CoUI components render on the server;
/// the compiled client hydrates the gallery and owns its interactive state.
Future<String> renderGalleryHtml(
  GalleryCatalog catalog,
  GalleryPageOptions options, {
  required GalleryImageUrl imageUrl,
}) async {
  final lightbox = <Map<String, Object?>>[];
  final imageIndices = <GalleryImage, int>{};
  for (final scenario in catalog.scenarios) {
    for (final image in scenario.images) {
      if (image.path.isEmpty) continue;
      imageIndices[image] = lightbox.length;
      lightbox.add({
        'src': imageUrl(image),
        'title': '${scenario.suite} / ${scenario.name}',
        'label': image.label,
        'status': image.status.name,
        'errors': image.errors,
        if (image.designComparison case final design?)
          'design': designJson(design, imageUrl),
        if (image.versions.isNotEmpty)
          'versions': versionsJson(image, imageUrl),
      });
    }
  }
  for (final baseline in catalog.baselines) {
    for (final scenario in baseline.removed) {
      for (final image in scenario.images) {
        if (image.path.isEmpty) continue;
        imageIndices[image] = lightbox.length;
        lightbox.add({
          'src': imageUrl(image),
          'title': '${scenario.suite} / ${scenario.name}',
          'label': '${image.label} · ${baseline.label}에만 있음',
          'status': image.status.name,
          'errors': const <String>[],
        });
      }
    }
  }

  jaspr.Jaspr.initializeApp();
  final data = GalleryPageData(
    catalog: catalog,
    title: options.title,
    plainTitle: options.plainTitle,
    currentVersion: options.currentVersion,
    metadata: options.metadata,
    links: options.links,
    generatedAt: options.generatedAt,
    imageUrl: imageUrl,
    imageIndices: imageIndices,
    previews: lightbox,
  );
  final response = await jaspr.renderComponent(
    GalleryApp(data: data),
    standalone: true,
  );
  if (response.statusCode != 200) {
    throw StateError('CoUI gallery rendering failed (${response.statusCode}).');
  }
  final body = utf8.decode(response.body);
  final theme = ThemeConfig.defaults();
  final head = StringBuffer()
    ..write('<meta charset="utf-8">')
    ..write(
      '<meta name="viewport" content="width=device-width, initial-scale=1">',
    )
    ..write('<meta name="generator" content="co_golden_gallery">')
    ..write('${galleryFavicons.map((icon) => icon.link).join('\n')}\n')
    ..write('<title>${escapeGalleryHtml(options.title)}</title>')
    ..write(
      '<style>${theme.cssVariables}${theme.darkVariableBlock}'
      '${theme.darkAutoVariableBlock}$galleryCouiCss</style>',
    )
    ..write('<style id="gallery-layout">${_css(options.brandColor)}</style>');
  if (options.noindex) {
    head.write('<meta name="robots" content="noindex, nofollow">');
  }
  return '<!doctype html><html lang="ko" data-theme="dark"><head>$head</head>'
      '<body><p id="gallery-startup" role="status" hidden>'
      '갤러리를 준비하고 있습니다…</p>'
      '<div id="gallery-app">'
      '<script>document.currentScript.parentElement.inert=true;'
      'document.getElementById("gallery-startup").hidden=false;</script>'
      '$body</div>'
      '<script type="application/json" id="gallery-data">'
      '${_jsonForScript(lightbox)}</script>'
      '<script type="application/json" id="gallery-page-data">'
      '${_jsonForScript(data.toJson())}</script>'
      '<script>$_clientScript</script></body></html>';
}

final _clientScript = utf8
    .decode(gzip.decode(base64Decode(galleryClientGzip)))
    .replaceAll(RegExp(r'</script', caseSensitive: false), r'<\/script');

String _jsonForScript(Object? value) {
  const slash = r'\';
  return jsonEncode(value)
      .replaceAll('<', '${slash}u003c')
      .replaceAll('>', '${slash}u003e')
      .replaceAll('&', '${slash}u0026');
}

// The colors and geometry follow cocode-home's site tokens. CoUI's semantic
// slots resolve to the same palette, while these page rules lay out the data.
String _css(String brand) {
  final lightBrand = brand.toUpperCase() == '#5BE0C8'
      ? '#167463'
      : 'color-mix(in srgb, $brand 55%, #000)';
  return '''
:root {
  --gallery-content-width: 1200px; --gallery-gutter: 24px;
  --bg: #0b0d0e; --surface: #121517; --panel: #181c1e;
  --ink: #e7eaeb; --secondary: #9aa1a3; --muted: #81888b;
  --line: #22282a; --line-strong: #343b3e;
  --soft: #181c1e; --fail: #e38b78; --fail-soft: #2b1b18; --on-fail: #0b0d0e;
  --ok: #5be0c8; --brand: $brand;
  --warn: #e3b341; --mark-design: #ff4fd8; --mark-widget: #2ec5ff; --mark-region: #ff6b5f;
  --mark-mask: #6a8dff;
  --coui-surface: 11 13 14; --coui-surface-container-low: 18 21 23;
  --coui-surface-bright: 18 21 23; --coui-surface-container: 24 28 30; --coui-on-surface: 231 234 235;
  --coui-on-surface-variant: 154 161 163; --coui-outline: 106 114 117;
  --coui-outline-variant: 34 40 42; --coui-primary: 231 234 235;
  --coui-on-primary: 11 13 14; --coui-error: 227 139 120;
  color-scheme: dark;
  font-family: Pretendard, "Apple SD Gothic Neo", "Segoe UI", system-ui, sans-serif;
}
@media (prefers-color-scheme: light) {
  :root[data-theme="system"] {
    --bg: #fafbfc; --surface: #ffffff; --panel: #eaeef0;
    --ink: #14161a; --secondary: #4a5053; --muted: #62686b;
    --line: #dce1e4; --line-strong: #bdc3c7;
    --soft: #eaeef0; --fail: #b53e24; --fail-soft: #fbece7; --on-fail: #ffffff;
    --ok: #167463; --brand: $lightBrand;
    --warn: #8a5f00; --mark-design: #b8128f; --mark-widget: #00699e; --mark-region: #c4291f;
    --mark-mask: #3a5bd9;
    --coui-surface: 250 251 252; --coui-surface-container-low: 255 255 255;
    --coui-surface-container: 234 238 240; --coui-on-surface: 20 22 26;
    --coui-on-surface-variant: 74 80 83; --coui-outline: 121 127 130;
    --coui-outline-variant: 220 225 228; --coui-primary: 20 22 26;
    --coui-on-primary: 243 245 247; --coui-error: 181 62 36;
    color-scheme: light;
  }
}
:root[data-theme="light"] {
  --bg: #fafbfc; --surface: #ffffff; --panel: #eaeef0;
  --ink: #14161a; --secondary: #4a5053; --muted: #62686b;
  --line: #dce1e4; --line-strong: #bdc3c7;
  --soft: #eaeef0; --fail: #b53e24; --fail-soft: #fbece7; --on-fail: #ffffff;
  --ok: #167463; --brand: $lightBrand;
    --warn: #8a5f00; --mark-design: #b8128f; --mark-widget: #00699e; --mark-region: #c4291f;
  --mark-mask: #3a5bd9;
  --coui-surface: 250 251 252; --coui-surface-container-low: 255 255 255;
  --coui-surface-container: 234 238 240; --coui-on-surface: 20 22 26;
  --coui-on-surface-variant: 74 80 83; --coui-outline: 121 127 130;
  --coui-outline-variant: 220 225 228; --coui-primary: 20 22 26;
  --coui-on-primary: 243 245 247; --coui-error: 181 62 36;
  color-scheme: light;
}
*, ::before, ::after { box-sizing: border-box; border: 0 solid; }
[hidden] { display: none !important; }
html { scroll-padding-top: 94px; }
body { margin: 0; min-height: 100vh; background: var(--bg); color: var(--ink); font-size: 14px; line-height: 1.6; }
.coui-root { width: 100%; color: var(--ink); font-family: inherit; }
#gallery-startup { position: fixed; inset-inline-end: 16px; inset-block-end: 16px; z-index: 6;
  padding: 8px 12px; border: 1px solid var(--line-strong); border-radius: 6px;
  background: var(--surface); color: var(--ink); }
a { color: var(--brand); }
:focus-visible { outline: 2px solid var(--brand); outline-offset: 2px; }
h1, h2, h3, p, figure, dl, dd { margin: 0; }
/* Keep the centered shell's gutter inside its own max-width. Percentage padding on
   a max-width child resolves against the viewport and shrinks content on wide screens. */
.top, .layout { max-width: calc(var(--gallery-content-width) + 2 * var(--gallery-gutter));
  margin-inline: auto; padding-inline: var(--gallery-gutter); }
.top { display: flex; flex-wrap: wrap; gap: 24px;
  justify-content: space-between; align-items: flex-end; padding-block: 56px 36px; }
.title { display: grid; gap: 12px; min-width: 0; }
h1 { font-size: clamp(30px, 4vw, 54px); line-height: 1.15; font-weight: 650; letter-spacing: -.035em; text-wrap: balance; }
.stats { display: flex; flex-wrap: wrap; gap: 6px 22px; padding: 0; list-style: none; color: var(--secondary); }
.stats b { color: var(--ink); font-variant-numeric: tabular-nums; }
.stats .bad b { color: var(--fail); }
.stats .good b { color: var(--ok); }
.meta { display: flex; flex-wrap: wrap; gap: 4px 18px; font-size: 12px; color: var(--muted); }
.meta div { display: flex; gap: 6px; }
.meta dt { font-weight: 600; }
.meta dd { font-family: ui-monospace, "SF Mono", Menlo, monospace; }
.actions { display: flex; flex-wrap: wrap; gap: 8px; }
.toolbar { position: sticky; top: 0; z-index: 5; display: flex; flex-wrap: wrap; gap: 12px 18px;
  align-items: flex-end; padding: 16px max(var(--gallery-gutter), calc((100% - var(--gallery-content-width)) / 2));
  background: var(--bg);
  border-block: 1px solid var(--line); }
.search-field { flex: 1 1 240px; min-width: 0; }
.gallery-select { width: clamp(96px, 11vw, 152px); min-width: 0; }
#visible { margin-inline-start: auto; color: var(--muted); font-variant-numeric: tabular-nums; }
.layout { display: grid; grid-template-columns: 220px minmax(0, 1fr);
  gap: 40px; padding-block: 36px 100px; }
.toc { position: sticky; top: 94px; align-self: start; max-height: calc(100vh - 118px); overflow: auto; }
/* The version filters add a second toolbar row. */
[data-versions="true"] .toc { top: 170px; max-height: calc(100vh - 194px); }
.toc h2 { margin: 20px 0 6px; color: var(--brand); font: 500 11px/1.5 ui-monospace, "SF Mono", Menlo, monospace;
  letter-spacing: .08em; text-transform: uppercase; }
.toc ul { margin: 0; padding: 0; list-style: none; display: grid; gap: 5px; }
.toc li { display: flex; gap: 8px; align-items: baseline; }
.toc-link { color: var(--secondary); text-decoration: none; overflow-wrap: anywhere; }
.toc-link:hover { color: var(--brand); }
.count { font: 500 11px/1.4 ui-monospace, "SF Mono", Menlo, monospace; color: var(--muted); white-space: nowrap; }
.count.fail { color: var(--fail); }
main, .suite, .scenario-content { grid-template-columns: minmax(0, 1fr); }
main { display: grid; gap: 56px; min-width: 0; }
.suite { display: grid; gap: 20px; }
.suite-title { padding-block-end: 12px; border-bottom: 1px solid var(--line-strong); font-size: 24px;
  font-weight: 600; letter-spacing: -.02em; overflow-wrap: anywhere; }
.suite.plain .suite-title { border-bottom-color: var(--line); }
.suite-note { margin-block-start: -8px; color: var(--secondary); font-size: 13px; }
.scenario { scroll-margin-top: 100px; }
.scenario-card { width: 100%; background: var(--surface) !important; border: 1px solid var(--line) !important;
  border-radius: 6px !important; box-shadow: none !important; }
.scenario-content { display: grid; gap: 18px; min-width: 0; }
.scenario-head { display: flex; flex-wrap: wrap; gap: 6px 12px; align-items: center; overflow-wrap: anywhere; }
.scenario-head h3 { font-size: 18px; font-weight: 600; letter-spacing: -.02em; }
.scenario-head p { color: var(--secondary); flex-basis: 100%; }
.badges { display: flex; gap: 6px; margin-inline-start: auto; }
.matrix-wrap { overflow-x: auto; border-block-start: 1px solid var(--line); }
.matrix [role="columnheader"], .matrix [role="rowheader"], [data-row-device] { white-space: nowrap; }
.matrix [role="cell"] { align-items: flex-start; }
.shot { position: relative; overflow: hidden; cursor: zoom-in; }
button.shot { height: auto; }
.shot-content { display: block; }
.shot img { display: block; height: 240px; width: auto; max-width: none; }
.shot.failed { outline: 2px solid var(--fail); outline-offset: -2px; }
.shot.missing { display: grid; place-items: center; gap: 4px; width: 120px; height: 240px;
  color: var(--fail); background: var(--fail-soft); cursor: default; }
.shot-flags { position: absolute; inset: 6px; display: flex; align-items: flex-start; flex-direction: column;
  gap: 4px; pointer-events: none; }
.shot-flags > * { max-width: 100%; word-break: keep-all; }
.errors { display: block; max-width: 320px; margin-block-start: 6px; font-size: 12px; color: var(--fail); }
.errors ul { margin: 4px 0 0; padding-inline-start: 16px; }
.cards { display: flex; flex-wrap: wrap; gap: 16px; }
.card { display: grid; gap: 6px; min-width: 0; max-width: 100%; }
.card figcaption { font-size: 12px; color: var(--secondary); overflow-wrap: anywhere; max-width: 320px; }
.card .shot img { height: auto; max-height: 220px; max-width: 100%; }
#gallery-page[data-design-only="true"] :is(.toc-suite, .toc li, .suite, .scenario, .card)[data-design-match="false"],
#gallery-page[data-empty="false"] #empty { display: none; }
.muted .shot,
#gallery-page[data-design-only="true"] .matrix [data-design-match="false"] .shot { filter: grayscale(1); }
#viewer { outline: none; }
#viewer > :first-child { justify-content: space-between; }
#viewer-title { font-weight: 600; overflow-wrap: anywhere; }
#viewer-label { color: var(--secondary); font-size: 12px; }
.viewer-actions { display: flex; }
#viewer-errors { margin: 0; padding-inline-start: 20px; color: var(--fail); font-size: 12px; }
.viewer-body { padding-block: 12px; display: grid; place-items: center; }
.viewer-body img { max-width: 100%; height: auto; }
.design-flag, .version-flag { background: var(--surface); }
.compare-tools { display: flex; gap: 12px; align-items: end; flex-wrap: wrap; padding-block-end: 12px; border-bottom: 1px solid var(--line); }
.compare-tools .gallery-select { width: 172px; max-width: 100%; }
#opacity-control { display: grid; grid-template-columns: 132px 4ch; align-items: center; }
#compare-opacity-label { grid-column: 1 / -1; }
#compare-opacity { touch-action: none; }
#compare-opacity:focus-visible { outline: 2px solid var(--brand); }
#compare-summary { font-size: 12px; color: var(--secondary); flex: 1 1 260px; }
#compare-note { flex-basis: 100%; font-size: 12px; color: var(--secondary); }
#compare-summary[data-status="sizeMismatch"] { color: var(--fail); }
#compare-stage { display: grid; width: 100%; align-items: start; justify-items: center; }
#compare-stage > figure { min-width: 0; width: 100%; }
#compare-stage img { display: block; margin: auto; }
#compare-stage figcaption { font-size: 12px; color: var(--secondary); padding-bottom: 6px; }
#compare-stage[data-mode="split"] { grid-template-columns: minmax(0, 1fr) minmax(0, 1fr); gap: 16px; }
#compare-stage[data-mode="overlay"] > figure { grid-area: 1 / 1; }
#compare-stage[data-mode="overlay"] figcaption { display: none; }
#compare-stage[data-mode="overlay"] #render-pane img { opacity: var(--render-opacity, .5); }
#compare-stage[data-mode="overlay"] #reference-marks { display: none; }
/* Every mode shows the images at their natural size, never enlarged, so the overlay keeps the
   design's pixel geometry; same-size images shrink together on narrow screens. The frame hugs
   its image, so the marks layer covers exactly the image even when a page stylesheet resizes it. */
.frame { position: relative; width: fit-content; max-width: 100%; margin: auto; }
.marks { position: absolute; inset: 0; width: 100%; height: 100%; pointer-events: none; overflow: visible; }
.marks rect { fill: none; stroke-width: 2px; vector-effect: non-scaling-stroke; }
.marks .mark-design { stroke: var(--mark-design); }
.marks .mark-widget { stroke: var(--mark-widget); stroke-dasharray: 6 3; }
.marks .mark-component { stroke: var(--mark-widget); stroke-dasharray: 2 3; opacity: .75; }
.marks .mark-area { stroke: var(--warn); }
.marks .mark-region { stroke: var(--mark-region); fill: color-mix(in srgb, var(--mark-region) 14%, transparent); }
.marks .mark-region.known { stroke-dasharray: 4 3; opacity: .7; }
.marks .mark-mask { stroke: var(--mark-mask); fill: color-mix(in srgb, var(--mark-mask) 16%, transparent); }
.marks .mark-selected { stroke-width: 3px; }
.viewer-body.has-analysis { grid-template-columns: minmax(0, 1fr) minmax(260px, 360px); place-items: start stretch; gap: 16px; }
.viewer-body.has-analysis #compare-stage { position: sticky; top: 0;
  max-height: calc(94vh - 104px); overflow: auto; }
.analysis-panel { display: grid; grid-template-columns: minmax(0, 1fr); gap: 10px; align-content: start; min-width: 0; font-size: 12px; color: var(--secondary); }
#analysis-summary { color: var(--ink); font-weight: 600; }
#analysis-summary[data-verdict="fail"] { color: var(--fail); }
#analysis-summary[data-verdict="undetermined"] { color: var(--warn); }
#analysis-summary[data-verdict="pass"] { color: var(--ok); }
.analysis-actions { display: flex; flex-wrap: wrap; gap: 4px 14px; align-items: center; }
.mark-legend { display: flex; flex-wrap: wrap; gap: 4px 12px; }
.legend::before { content: ""; display: inline-block; width: 12px; height: 8px; margin-inline-end: 5px;
  border: 2px solid currentColor; vertical-align: -1px; }
.legend-design { color: var(--mark-design); }
.legend-widget { color: var(--mark-widget); }
.legend-region { color: var(--mark-region); }
.legend-mask { color: var(--mark-mask); }
.finding-group h3 { margin: 6px 0 4px; font-size: 12px; font-weight: 600; color: var(--ink); }
.finding-group h3 .count { margin-inline-start: 2px; }
.finding-group ul, .analysis-regions ul, .analysis-warnings { margin: 0; padding: 0; list-style: none; display: grid; gap: 6px; }
button.analysis-item-button { height: auto; min-height: 40px; justify-content: start; white-space: normal; text-align: start; }
.analysis-button-content { display: grid; grid-template-columns: minmax(0, 1fr); min-width: 0;
  gap: 3px; font-size: 12px; line-height: 1.5; overflow-wrap: anywhere; }
.finding[data-severity="error"] { border-inline-start-color: var(--fail); }
.finding[data-severity="warning"] { border-inline-start-color: var(--warn); }
button.finding[aria-pressed="true"], button.region[aria-pressed="true"] { outline: 2px solid var(--brand); outline-offset: 1px; }
.known button.finding, .known button.region { border-style: dashed; opacity: .8; }
.sev { font-weight: 700; }
.finding[data-severity="error"] .sev { color: var(--fail); }
.finding[data-severity="warning"] .sev { color: var(--warn); }
.finding-diffs { font-family: ui-monospace, "SF Mono", Menlo, monospace; overflow-wrap: anywhere; }
.finding-design, .finding-widget, .finding-component, .finding-hint { color: var(--secondary); overflow-wrap: anywhere; }
.finding-owner { color: var(--ink); font-weight: 600; }
.finding-where { font: 11px/1.4 ui-monospace, "SF Mono", Menlo, monospace; color: var(--brand); overflow-wrap: anywhere; }
.finding-known { margin: 2px 0 0; font-size: 11px; color: var(--muted); }
button.region code { font: 11px/1.4 ui-monospace, "SF Mono", Menlo, monospace; color: var(--brand); }
.analysis-regions li.mask, .analysis-warnings li, .muted-note { color: var(--muted); }
@media (max-width: 900px) {
  .layout { grid-template-columns: minmax(0, 1fr); gap: 24px; }
  .toc, [data-versions="true"] .toc { position: static; max-height: none; }
  .shot img { height: 180px; }
  .viewer-body.has-analysis { grid-template-columns: minmax(0, 1fr); }
  .viewer-body.has-analysis #compare-stage { position: static; }
}
@media (prefers-reduced-motion: reduce) { * { scroll-behavior: auto !important; } }
''';
}
