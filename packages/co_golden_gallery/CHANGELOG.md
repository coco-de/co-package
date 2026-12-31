# Changelog

## [0.6.0-beta.5](https://github.com/coco-de/co-package/compare/co_golden_gallery-v0.6.0-beta.4...co_golden_gallery-v0.6.0-beta.5) (2026-12-31)

### 기능

- `--baseline <버전>=<디렉터리>`로 이전 버전의 캡처를 하나 이상 넘기면 화면별로 달라진 픽셀, 크기 변경, 추가와 삭제를 비교합니다.
- 갤러리에서 비교 버전을 고르고 바뀐 화면만 볼 수 있습니다. 이미지 다이얼로그에서 Figma 시안과 이전 버전을 바꿔 가며 겹쳐 보기, 나란히 보기, 차이 이미지로 확인합니다.
- `--summary` JSON의 `versionComparisons`와 `--version-report` Markdown으로 버전 차이와 새로 생긴 디자인 불일치를 확인합니다.

## [0.6.0-beta.4](https://github.com/coco-de/co-package/compare/co_golden_gallery-v0.6.0-beta.3...co_golden_gallery-v0.6.0-beta.4) (2026-12-15)

### 버그 수정

- 디자인 차이 필터를 켜거나 끌 때 갤러리 목록을 다시 만들지 않아 큰 캡처 세트에서도 빠르게 반응합니다.

## [0.6.0-beta.3](https://github.com/coco-de/co-package/compare/co_golden_gallery-v0.6.0-beta.2...co_golden_gallery-v0.6.0-beta.3) (2026-12-15)

### 버그 수정

- 큰 갤러리에서 브라우저 초기화를 단축하고 버튼을 사용할 수 있을 때까지 준비 상태를 보여 줍니다.

## [0.6.0-beta.2](https://github.com/coco-de/co-package/compare/co_golden_gallery-v0.6.0-beta.1...co_golden_gallery-v0.6.0-beta.2) (2026-12-14)

### 버그 수정

- 좁은 화면에서 긴 시나리오 제목과 이미지 표가 페이지 폭을 늘리지 않도록 수정했습니다. 이미지 다이얼로그가 뷰포트 안에 표시됩니다.

## [0.6.0-beta.1](https://github.com/coco-de/co-package/compare/co_golden_gallery-v0.5.1...co_golden_gallery-v0.6.0-beta.1) (2026-12-14)

### 의존성

- CoUI Web을 0.203.0으로 올리고 갤러리의 CSS와 브라우저 번들을 다시 생성했습니다.
- Jaspr 0.24.0-beta.3을 사용합니다. 갤러리를 실행하려면 Dart 3.13 이상이 필요합니다.

## [0.5.1](https://github.com/coco-de/co-package/compare/co_golden_gallery-v0.5.0...co_golden_gallery-v0.5.1) (2026-12-07)

### 버그 수정

- 이미지 비교 다이얼로그에서 긴 분석 항목과 코드 위치가 패널 너비 안에서 줄바꿈됩니다.

## [0.5.0](https://github.com/coco-de/co-package/compare/co_golden_gallery-v0.4.0...co_golden_gallery-v0.5.0) (2026-12-07)

### 기능

- CoUI Web 0.197.1과 bloc_signals로 갤러리 검색, 필터, 테마, 이미지 비교 화면을 재구축했습니다. ([#169](https://github.com/coco-de/co-package/pull/169))
- CoUI 다이얼로그 바깥을 탭하거나 Escape를 누르면 이미지 미리보기가 닫히고 썸네일로 포커스가 돌아갑니다.
- 생성한 HTML에 브라우저 클라이언트와 CoUI 스타일을 포함합니다.

## [0.4.0](https://github.com/coco-de/co-package/compare/co_golden_gallery-v0.3.1...co_golden_gallery-v0.4.0) (2026-12-03)


### 기능

* **examples:** apply latest CoUI and deploy all playgrounds ([85ec91c](https://github.com/coco-de/co-package/commit/85ec91c17c9e7d308c7cea2c9718f5480a20e52a))
* **examples:** refresh all playgrounds with latest CoUI and Pages deployment ([d8b5c12](https://github.com/coco-de/co-package/commit/d8b5c12e234a25cb9cd86c348d3cb6f678185f47))
* **examples:** refresh CoUI playgrounds and GitHub Pages ([#126](https://github.com/coco-de/co-package/issues/126)) ([85ec91c](https://github.com/coco-de/co-package/commit/85ec91c17c9e7d308c7cea2c9718f5480a20e52a))


### 버그 수정

* **co-golden-gallery:** 🐛 갤러리 옆 보고서의 상대 링크 지원 ([e3ecdb2](https://github.com/coco-de/co-package/commit/e3ecdb2ca0251dc63e48fd8bebc6b33add0686d5))
* **co-golden:** 🐛 디자인 분석 오판과 갤러리 보고서 링크 개선 ([#134](https://github.com/coco-de/co-package/issues/134)) ([1c57775](https://github.com/coco-de/co-package/commit/1c57775df01c58dc90614ed5c5417366dadcf612))
* **co-golden:** 🐛 숨김·빈 글상자·줄 수 분석 오판과 갤러리 보고서 링크 개선 ([1c57775](https://github.com/coco-de/co-package/commit/1c57775df01c58dc90614ed5c5417366dadcf612))


### 문서

* **co-golden-gallery:** 📝 골든 갤러리와 기준 이미지를 S3 에 보관하는 방법 ([#122](https://github.com/coco-de/co-package/issues/122)) ([5247599](https://github.com/coco-de/co-package/commit/5247599add58a2359d9d16d293ad0b0980bb47b4))

## [0.3.1](https://github.com/coco-de/co-package/compare/co_golden_gallery-v0.3.0...co_golden_gallery-v0.3.1) (2026-10-26)


### 버그 수정

* **co-golden-gallery:** 🐛 겹쳐 보기에서 오류 표시가 이미지 밖으로 늘어나던 문제 수정 ([#117](https://github.com/coco-de/co-package/issues/117)) ([7746b80](https://github.com/coco-de/co-package/commit/7746b80d0c5627c858991c1fd201e9e0f8cfcf20))

## [0.3.0](https://github.com/coco-de/co-package/compare/co_golden_gallery-v0.2.2...co_golden_gallery-v0.3.0) (2026-10-26)


### 기능

* **co-golden:** ✨ Figma 원본과 구현을 골든 갤러리에서 비교 ([#115](https://github.com/coco-de/co-package/issues/115)) ([1fe6506](https://github.com/coco-de/co-package/commit/1fe6506c32455834fc81e202f1afcb83e922999c)), closes [#114](https://github.com/coco-de/co-package/issues/114)
* **co-golden:** ✨ Figma와 다른 서체·위젯·컴포넌트를 소스 위치와 함께 리포트 ([#116](https://github.com/coco-de/co-package/issues/116)) ([6391480](https://github.com/coco-de/co-package/commit/6391480bad79bb84517c736b8796a669b4adcb38))


### 버그 수정

* **co-golden-gallery:** support CoUI v2 badge APIs ([#113](https://github.com/coco-de/co-package/issues/113)) ([8c6f549](https://github.com/coco-de/co-package/commit/8c6f549a0423e9c358275a4a1139fd8df58b324b))


### 상세

- Show co_golden design analyses: a tolerance verdict line, a findings panel
  grouped by category (font loading, frame, missing/extra, component,
  typography, content, color, layout, shape, pixels) with design →
  implementation values, Figma nodes, widget source locations, components,
  fix hints, and known differences, SVG marks on the design and the
  implementation, region and mask overlays, and a tolerance difference mode.
  Thumbnails and the design filter follow the verdict when present.
- Copy and serve design reports and tolerance maps like other auxiliary
  assets; reject unsafe paths, unreadable or newer reports, and reports that
  belong to another variant.
- Extend `--summary` with `designVerdicts`, `designFindingCounts`, per-variant
  `analysis`, and a flattened `designFindings` list, and add
  `--design-report <file.md>` for AI agents and pull request comments.
- Add per-variant Figma/design comparisons: opacity overlay, side-by-side,
  reference and exact diff views, source links, design-differences filtering,
  and summary metadata. Preserve old manifests and all asset-serving modes;
  reject unsafe comparison paths and expose incompatible pixel geometry.
- Migrate scenario badges to CoUI v2 tone/variant APIs and require coui_web 0.162.0.

## [0.2.2](https://github.com/coco-de/co-package/compare/co_golden_gallery-v0.2.1...co_golden_gallery-v0.2.2) (2026-09-30)


### 문서

* **co_golden_gallery:** 📝 GitHub Pages 하위 경로 배포 안내 ([#36](https://github.com/coco-de/co-package/issues/36)) ([c20ae2c](https://github.com/coco-de/co-package/commit/c20ae2c0c6bb5b6c0be335810bdf2a7145894ec9)), closes [#34](https://github.com/coco-de/co-package/issues/34)

## [0.2.1](https://github.com/coco-de/co-package/compare/co_golden_gallery-v0.2.0...co_golden_gallery-v0.2.1) (2026-09-30)


### 버그 수정

* **co_golden_gallery:** 🐛 넓은 화면에서 갤러리 본문 폭이 줄어드는 문제 수정 ([2cf03e8](https://github.com/coco-de/co-package/commit/2cf03e8cc9a17b1c4030c74b2f54ea07bfb226d6))
* **co_golden_gallery:** 🐛 넓은 화면에서 갤러리 콘텐츠 폭 수축 수정 ([0ee4ab4](https://github.com/coco-de/co-package/commit/0ee4ab47ea687a5dd666901e0b2f99fc11f72f63))

## [0.2.0](https://github.com/coco-de/co-package/compare/co_golden_gallery-v0.1.0...co_golden_gallery-v0.2.0) (2026-09-29)


### 기능

* **co-golden-gallery:** ✨ cocode 파비콘 세트 — cocode.im 과 같은 SVG · 32px · apple-touch-icon ([adbfaee](https://github.com/coco-de/co-package/commit/adbfaeedfeb07f541d998c8ff125b8f455894da4))
* **co-golden-gallery:** CoUI Web과 cocode.im 스타일 적용 ([#12](https://github.com/coco-de/co-package/issues/12)) ([a1f1cca](https://github.com/coco-de/co-package/commit/a1f1cca063a27676ba92a1eb3150d938a5e735fb))
* **co-golden:** ✨ co_golden · co_golden_gallery — 골든 매트릭스 러너와 정적 갤러리 생성기 ([#8](https://github.com/coco-de/co-package/issues/8)) ([5e7080d](https://github.com/coco-de/co-package/commit/5e7080dd36716765d028f755fa6986616061922c))


### 버그 수정

* **co-golden-gallery:** 🐛 필터가 숨긴 요소가 보이던 문제 · 격자 축 순서 · 축 없는 이미지 구역 · favicon ([d34c91b](https://github.com/coco-de/co-package/commit/d34c91b7ff0cb679eb8de4e72f1dad0b575d14ff))


### 상세

- Render the gallery with Jaspr and `coui_web` components, using the
  `cocode-home` dark-first style and mint accent while retaining single-file
  HTML output and the existing CLI options. Document the CoUI overrides needed
  by downstream runner projects.

## 0.1.0

- Initial release: `co_golden_gallery build` turns co_golden run manifests
  and plain PNG trees into one self-contained `index.html` with a device ×
  variant grid per scenario, search and filters, and a lightbox.
- Images are referenced locally, copied with `--copy-images`, or served from
  `--asset-base-url`; `--noindex`, `--meta`, `--link`, and `--summary` for
  publishing pipelines.
- Strict input handling: foreign or newer manifests, missing images, and
  conflicting inputs fail with exit code 65.
