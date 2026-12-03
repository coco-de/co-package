# Changelog

## [0.4.0](https://github.com/coco-de/co-package/compare/open_board-v0.3.2...open_board-v0.4.0) (2026-12-03)


### 기능

* **examples:** apply latest CoUI and deploy all playgrounds ([85ec91c](https://github.com/coco-de/co-package/commit/85ec91c17c9e7d308c7cea2c9718f5480a20e52a))
* **examples:** refresh all playgrounds with latest CoUI and Pages deployment ([d8b5c12](https://github.com/coco-de/co-package/commit/d8b5c12e234a25cb9cd86c348d3cb6f678185f47))
* **examples:** refresh CoUI playgrounds and GitHub Pages ([#126](https://github.com/coco-de/co-package/issues/126)) ([85ec91c](https://github.com/coco-de/co-package/commit/85ec91c17c9e7d308c7cea2c9718f5480a20e52a))
* **open_board:** ✨ 텍스트 박스 표시 서체 설정 추가 ([#149](https://github.com/coco-de/co-package/issues/149)) ([1680f7c](https://github.com/coco-de/co-package/commit/1680f7c3b221d94d84be24da92b4d9a01f4501e9))
* **web:** ✨ 웹 첫 로딩 스플래시 — 코코드 로고(CO.) (coco-de/cocode[#1473](https://github.com/coco-de/co-package/issues/1473)) ([#125](https://github.com/coco-de/co-package/issues/125)) ([fbb8cda](https://github.com/coco-de/co-package/commit/fbb8cda9b675fa842093d051d123b2e17546d7ba))


### 버그 수정

* **open_board:** 🐛 터치가 겹쳐도 스타일러스 획 입력 유지 ([#151](https://github.com/coco-de/co-package/issues/151)) ([428123d](https://github.com/coco-de/co-package/commit/428123d45fefa948a0c89ad7806987535b1a27b3))
* **open_board:** 🐛 텍스트 선택 테두리 여백 설정 지원 (unibook[#15207](https://github.com/coco-de/co-package/issues/15207)) ([#150](https://github.com/coco-de/co-package/issues/150)) ([dc167ea](https://github.com/coco-de/co-package/commit/dc167eae9be785d604e603625c3165be57a51338))
* **open_board:** 🐛 필기 중 펜 끝까지 획을 표시한다 ([#160](https://github.com/coco-de/co-package/issues/160)) ([5ba8b97](https://github.com/coco-de/co-package/commit/5ba8b97f046c62ea3249327a0ccdfaa60994f975))


### 되돌림

* **open_board:** ⏪ 핀치 줌 dead-zone 되돌림 — 옛 저장소 되돌림이 main 으로만 머지돼 이관에서 누락 (unibook[#15080](https://github.com/coco-de/co-package/issues/15080)) ([#119](https://github.com/coco-de/co-package/issues/119)) ([9e30f82](https://github.com/coco-de/co-package/commit/9e30f82cb78c3ce14db1d50e4d655f027893f217))

## [0.3.2](https://github.com/coco-de/co-package/compare/open_board-v0.3.1...open_board-v0.3.2) (2026-10-26)


### 버그 수정

* **open_board:** 🐛 선택한 텍스트 재탭으로 편집 지원 (UB-821) ([#110](https://github.com/coco-de/co-package/issues/110)) ([599dcb4](https://github.com/coco-de/co-package/commit/599dcb43300285d56648f4904acfefc74d1ca587))

## [0.3.1](https://github.com/coco-de/co-package/compare/open_board-v0.3.0...open_board-v0.3.1) (2026-10-19)


### 버그 수정

* **open_board:** 🐛 실행 취소 · 다시 실행과 취소로 끝난 획도 완료(onScribbleFinished)를 알린다 ([b290e57](https://github.com/coco-de/co-package/commit/b290e57885cf552db5fb2b93f94eb4a02f56744d))
* **open_board:** 🐛 실행 취소 · 다시 실행과 취소로 끝난 획도 완료(onScribbleFinished)를 알린다 ([cc573a0](https://github.com/coco-de/co-package/commit/cc573a0bb41498755c0fc3f328ca0ae91dfc6ddd))

## [0.3.0](https://github.com/coco-de/co-package/compare/open_board-v0.2.0...open_board-v0.3.0) (2026-10-04)


### 기능

* **open_board:** 🌐 예제 앱 11개 언어 · 다크 테마 · 포털 이어받기 (+ 패키지 표시 문구 주입) ([#43](https://github.com/coco-de/co-package/issues/43)) ([#49](https://github.com/coco-de/co-package/issues/49)) ([f578dd5](https://github.com/coco-de/co-package/commit/f578dd54d009609f73fea0c2d99b7a883040eb4b))


### 버그 수정

* **examples:** 💄 부팅 전 배경을 넘겨받은 테마로 — 흰 화면 깜빡임 제거 (+ co_demo_prefs 권고) ([#52](https://github.com/coco-de/co-package/issues/52)) ([#54](https://github.com/coco-de/co-package/issues/54)) ([3e242da](https://github.com/coco-de/co-package/commit/3e242dab95d767a9a1d4360593311cd3b0a5b6e7))

## [0.2.0](https://github.com/coco-de/co-package/compare/open_board-v0.1.0...open_board-v0.2.0) (2026-09-29)


### 기능

* **scribble:** ✨ 멀티디바이스 뷰어 — 필기 중심점 기준 재생 ([#288](https://github.com/coco-de/co-package/issues/288)) ([#289](https://github.com/coco-de/co-package/issues/289)) ([53d6ea8](https://github.com/coco-de/co-package/commit/53d6ea8e5a9a0acd6aa59d1b8d9bba8dcb8b6484))
* **scribble:** ✨ 이미지 멤버십 편집 토큰 제공 ([#285](https://github.com/coco-de/co-package/issues/285)) ([#286](https://github.com/coco-de/co-package/issues/286)) ([7d8cefe](https://github.com/coco-de/co-package/commit/7d8cefe829dd53f56e3d5b0c9ed14a2032683289))


### 버그 수정

* **example:** 🐛 html 0.15.6 고정 — html 0.15.7 이 flutter_html 3.0.0 컴파일을 깨뜨림 ([#223](https://github.com/coco-de/co-package/issues/223)) ([#284](https://github.com/coco-de/co-package/issues/284)) ([f40e435](https://github.com/coco-de/co-package/commit/f40e43584c7e6efcb318f0268cddf057eccab6d4))
* **scribble:** 🐛 iOS Apple Pencil 필압을 Apple 정의(force 1.0 = 평균)로 정규화 (UB-633 재보고) ([#7](https://github.com/coco-de/co-package/issues/7)) ([a2f7a3c](https://github.com/coco-de/co-package/commit/a2f7a3c368fdbff9ca95b860da3bf4f495ae418c))
* **scribble:** 🐛 펜 필압 응답 곡선 — 평소 필기 압력이 두께로 드러나게 (UB-633) ([#290](https://github.com/coco-de/co-package/issues/290)) ([e00f17b](https://github.com/coco-de/co-package/commit/e00f17bc2e3b17ee68c8a3afcf0982fd6bf8d1a9))
* **text:** 🐛 인라인 텍스트박스 입력 중 마지막 글자 클립 수정 (UB-695) ([#287](https://github.com/coco-de/co-package/issues/287)) ([7ef84a2](https://github.com/coco-de/co-package/commit/7ef84a255a7c1610274991aaf20eb7d4b84ca274))

## [0.1.0](https://github.com/coco-de/open-board/compare/v0.0.1...v0.1.0) (2026-09-05)


### 기능

* **lasso:** ✨ 신규 선택 진입 후보를 호스트가 판정하는 canSelectItem seam (kobic unibook[#12445](https://github.com/coco-de/open-board/issues/12445), UB-639) ([#276](https://github.com/coco-de/open-board/issues/276)) ([6257cf9](https://github.com/coco-de/open-board/commit/6257cf944833c764941a5867d8564bc61ccc1fb0))
* **scribble:** ✨ Stroke.id 도입 + 필드 열거 복사 유실 제거 (kobic [#12846](https://github.com/coco-de/open-board/issues/12846)) ([#279](https://github.com/coco-de/open-board/issues/279)) ([96b121e](https://github.com/coco-de/open-board/commit/96b121e944c26d297ae1e7274eb698559f10b4a8))


### 버그 수정

* **ci:** 💚 example pub get 의 private git 의존성 fetch 에 토큰 인증 주입 ([#267](https://github.com/coco-de/open-board/issues/267)) ([df4b563](https://github.com/coco-de/open-board/commit/df4b5634301c1cb2ad9ad4e9e115e4b9dcc0789e))
* **ci:** 💚 잡 타임아웃 15→30분 — cold Flutter SDK 다운로드가 취소 악순환을 만든다 ([#268](https://github.com/coco-de/open-board/issues/268)) ([1cac87d](https://github.com/coco-de/open-board/commit/1cac87d2dad52a81d6e699350691b0cd2b3efca2))
* **eraser:** 프레임 드롭으로 인한 지우개 현 관통(tunneling) 방지 ([#254](https://github.com/coco-de/open-board/issues/254)) ([#255](https://github.com/coco-de/open-board/issues/255)) ([4de9321](https://github.com/coco-de/open-board/commit/4de9321e08c5a4faefb98e8c26c062b6eb25a645))
* **scribble:** 🐛 onScribbleFinished 를 ScribbleNotifier 중앙 훅으로 재설계 ([#259](https://github.com/coco-de/open-board/issues/259) 대체) ([#260](https://github.com/coco-de/open-board/issues/260)) ([a57a494](https://github.com/coco-de/open-board/commit/a57a494062aefca84293c9ca0a6d1a831ca71ba1))
* **scribble:** 🐛 링크 위 짧은 탭 필기 잔상 제거 — 지연 시작(deferred start) API 도입 ([#258](https://github.com/coco-de/open-board/issues/258)) ([28be629](https://github.com/coco-de/open-board/commit/28be6291295029e2d431aabe3f0ffaa6683abde2))
* **scribble:** 🐛 올가미 이동/변형 완료 시 onScribbleFinished 미발화 수정 ([#259](https://github.com/coco-de/open-board/issues/259)) ([20f4a9d](https://github.com/coco-de/open-board/commit/20f4a9d551a2098a5eea1ba2e4e471b7aa8c95aa))
* **scribble:** 🐛 원본 보존용 저장 변환과 파일 작업 순서 보장 (unibook [#13174](https://github.com/coco-de/open-board/issues/13174)) ([d8c9c86](https://github.com/coco-de/open-board/commit/d8c9c860a845c00a86b517dd84eaf02154ccf86d))
* **scribble:** 🐛 자유 도형 인식 민감도 개선 — 손그림 정밀도 요구 완화 (kobic [#12152](https://github.com/coco-de/open-board/issues/12152)) ([#263](https://github.com/coco-de/open-board/issues/263)) ([ae5f7bf](https://github.com/coco-de/open-board/commit/ae5f7bfa46cb85813c93038a1150b718f0187489))
* **scribble:** 🐛 지터로 인한 코너 과다 검출 방지 — 삼각형·사각형 오각형/육각형 오분류 차단 (UB-555 3차) ([#265](https://github.com/coco-de/open-board/issues/265)) ([4ec2a0d](https://github.com/coco-de/open-board/commit/4ec2a0daba5a58b56ed9ce5839f0a6561099dc7e))
* **scribble:** 🐛 파일 저장 변환과 저장·삭제 순서 보장 ([#280](https://github.com/coco-de/open-board/issues/280)) ([a10fbb0](https://github.com/coco-de/open-board/commit/a10fbb05e98ba68d6d5be881f686991868caa0ea))
* **text:** 🐛 InlineTextEditor 오버레이 좌표가 조상 스케일 변환을 무시하던 결함 수정 (kobic UB-626, unibook[#12409](https://github.com/coco-de/open-board/issues/12409)) ([#278](https://github.com/coco-de/open-board/issues/278)) ([e4d38ba](https://github.com/coco-de/open-board/commit/e4d38ba236a0186c74149d23b3009e54d41c35c3))
* **text:** 🐛 다른 도구 모드에서 이미 선택된 텍스트박스 재드래그 시 이동 대신 선택 해제되던 결함 수정 (kobic UB-595 후속) ([#271](https://github.com/coco-de/open-board/issues/271)) ([72d190d](https://github.com/coco-de/open-board/commit/72d190d3b07eb8e6eb0444dbbea892c5f3246b6e))
* **text:** 🐛 무동작 링크 버튼 제거 + 선택 없이도 링크 추가 (kobic [#9838](https://github.com/coco-de/open-board/issues/9838)) ([#256](https://github.com/coco-de/open-board/issues/256)) ([6926c11](https://github.com/coco-de/open-board/commit/6926c11623dcdec6833314f02cca4e8fa09ceb41))
* **text:** 🐛 손가락 재드래그가 kTouchDelay(30ms) 안에 움직이면 선택이 풀리던 레이스 수정 (kobic UB-595 후속) ([#272](https://github.com/coco-de/open-board/issues/272)) ([26f5222](https://github.com/coco-de/open-board/commit/26f52222b493a3621f9d2f8d6b5ac8a921b894f7))
* **text:** 🐛 인라인 텍스트 에디터 — 가려지지 않는 터치 지점은 도킹하지 않음 ([#252](https://github.com/coco-de/open-board/issues/252)) ([cc8f6f6](https://github.com/coco-de/open-board/commit/cc8f6f6c2d47f0d533149e9a57ce4249dae232e3)), closes [#251](https://github.com/coco-de/open-board/issues/251)
* **text:** 🐛 인라인 텍스트박스 날짜 버튼 제거 — 완료 버튼으로 교체 (kobic UB-631) ([#275](https://github.com/coco-de/open-board/issues/275)) ([18a2f95](https://github.com/coco-de/open-board/commit/18a2f952337f9ee9e4b15d3615a1b5b6d5825ff8))
* **text:** 🐛 텍스트박스 변형 핸들이 스타일러스에서 완전 무반응이던 결함 수정 (kobic UB-595) ([#269](https://github.com/coco-de/open-board/issues/269)) ([54b6ebb](https://github.com/coco-de/open-board/commit/54b6ebb6077c5e21958878ab412318cfd45b44d5))
* **text:** 🐛 텍스트박스 선택 후 다른 도구로 전환하면 손가락 컨트롤 조작 불가 수정 (kobic UB-595 후속) ([#270](https://github.com/coco-de/open-board/issues/270)) ([5332614](https://github.com/coco-de/open-board/commit/5332614f7f2092f9402adcab86e20985210f81d8))
* **text:** 🐛 텍스트박스 입력 확정 시 소프트 줄바꿈 유지 — 커밋 폭 저장·반영 (kobic UB-627/UB-632) ([#277](https://github.com/coco-de/open-board/issues/277)) ([987121a](https://github.com/coco-de/open-board/commit/987121a5c3d260d1fe76a34e89acf4a4a1cc2567))

## 0.0.1

* TODO: Describe initial release.
