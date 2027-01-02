/// `.feature` 의 한글 주석을 「시작 · 번호 · ✓」 의 유저저니로 바꾼다.
library;

import 'package:co_bdd/src/generator/feature_parser.dart';
import 'package:co_bdd/src/readable/korean_sentence.dart';

/// 줄의 종류.
enum ReadableKind {
  /// 시작할 때의 상태 (`Given`).
  start,

  /// 하는 일 (`When`) — 번호가 붙는다.
  action,

  /// 시험이 확인하는 것 (`Then`).
  check,
}

/// 읽기 쉬운 줄 하나.
final class ReadableLine {
  /// [ReadableLine]을 생성합니다.
  const ReadableLine(this.kind, this.text, {this.number});

  /// 줄의 종류.
  final ReadableKind kind;

  /// 맺은 문장.
  final String text;

  /// 행동의 차례 — [ReadableKind.action] 에만 있다.
  final int? number;

  /// JSON 으로 옮긴다.
  Map<String, Object?> toJson() => {
    'kind': kind.name,
    if (number != null) 'number': number,
    'text': text,
  };
}

/// 유저저니 하나 — 시나리오 하나에서 나온다.
final class ReadableScenario {
  /// [ReadableScenario]를 생성합니다.
  const ReadableScenario({
    required this.name,
    required this.title,
    required this.tags,
    required this.lines,
    required this.examples,
  });

  /// `.feature` 의 영어 제목 (줄 끝 주석은 뺀다).
  final String name;

  /// 한글 제목.
  final String title;

  /// 시나리오 태그.
  final List<String> tags;

  /// 시작 · 행동 · 확인.
  final List<ReadableLine> lines;

  /// `Examples:` 표의 줄.
  final List<String> examples;

  /// JSON 으로 옮긴다.
  Map<String, Object?> toJson() => {
    'name': name,
    'title': title,
    'tags': tags,
    'lines': [for (final line in lines) line.toJson()],
    'examples': examples,
  };
}

/// 읽기 쉬운 기능 하나와, 바꾸지 못한 곳.
final class ReadableFeature {
  /// [ReadableFeature]를 생성합니다.
  const ReadableFeature({
    required this.name,
    required this.title,
    required this.background,
    required this.scenarios,
    required this.problems,
  });

  /// `.feature` 의 영어 제목 (줄 끝 주석은 뺀다).
  final String name;

  /// 한글 제목.
  final String title;

  /// 모든 시나리오의 공통 시작.
  final List<ReadableLine> background;

  /// 시나리오.
  final List<ReadableScenario> scenarios;

  /// 한글 주석이 없거나 끝말을 맺지 못한 곳. 비어 있어야 믿을 수 있는 문서다.
  final List<String> problems;

  /// JSON 으로 옮긴다.
  Map<String, Object?> toJson() => {
    'name': name,
    'title': title,
    'background': [for (final line in background) line.toJson()],
    'scenarios': [for (final scenario in scenarios) scenario.toJson()],
  };

  /// 마크다운으로 옮긴다. 제목은 [level] 단계부터 쓴다.
  String toMarkdown({int level = 2}) {
    final out = ['${'#' * level} $title', ''];
    if (background.isNotEmpty) {
      out.addAll(['**공통**', '', ...markdownLines(background), '']);
    }
    for (final scenario in scenarios) {
      out.addAll([
        '${'#' * (level + 1)} ${scenario.title}',
        '',
        ...markdownLines(scenario.lines),
        for (final row in scenario.examples) '- 예시: $row',
        '',
      ]);
    }
    return '${out.join('\n').trimRight()}\n';
  }
}

/// 줄을 마크다운 목록으로 옮긴다. 확인은 앞선 행동 아래에 들여 쓴다.
List<String> markdownLines(List<ReadableLine> lines) {
  final out = <String>[];
  var inAction = false;
  for (final line in lines) {
    switch (line.kind) {
      case ReadableKind.start:
        inAction = false;
        out.add('- 시작: ${line.text}');
      case ReadableKind.action:
        if (out.isNotEmpty && !inAction) out.add('');
        inAction = true;
        out.add('${line.number}. ${line.text}');
      case ReadableKind.check:
        out.add('${inAction ? '   ' : ''}- ✓ ${line.text}');
    }
  }
  return out;
}

/// `.feature` 본문을 읽기 쉽게 바꾼다.
///
/// - [hiddenSteps] : 시험 뒷정리처럼 보이지 않을 step 문장(영어 원문). 시나리오
///   **끝**에 있을 때만 숨긴다 — 가운데 있으면 행동의 일부다.
/// - [strip] : 주석에서 덜어낼 표기(추적용 번호 등).
/// - [endings] : 기본 규칙으로 맺을 수 없는 마지막 낱말 → 바꿀 말.
/// - [subject] : 행동 맨 앞에서 뺄 주어.
ReadableFeature readFeature(
  String content, {
  Set<String> hiddenSteps = const {},
  List<RegExp> strip = const [],
  Map<String, String> endings = const {},
  String subject = '사용자가',
}) {
  final feature = parseFeature(content);
  final problems = <String>[];

  String clean(String comment) {
    var text = comment.trim();
    for (final pattern in strip) {
      text = text.replaceAll(pattern, '');
    }
    return text.trim();
  }

  String titleOf(String name, String comment) {
    final title = clean(comment);
    if (!RegExp('[가-힣]').hasMatch(title)) {
      problems.add('제목에 한글 주석이 없다: $name');
    }
    return title;
  }

  List<ReadableLine> linesOf(List<Step> all, String where) {
    final steps = [...all];
    while (steps.length > 1 && hiddenSteps.contains(steps.last.text)) {
      steps.removeLast();
    }
    final lines = <ReadableLine>[];
    var kind = ReadableKind.start;
    var number = 0;
    var pending = '';
    for (final (at, step) in steps.indexed) {
      kind = switch (step.keyword) {
        'Given' => ReadableKind.start,
        'When' => ReadableKind.action,
        'Then' => ReadableKind.check,
        _ => kind,
      };
      var text = clean(step.comment);
      if (text.isEmpty) {
        problems.add('step 에 한글 주석이 없다: $where / ${step.text}');
        continue;
      }
      if (kind == ReadableKind.action) {
        for (final word in ['그리고 ', if (subject.isNotEmpty) '$subject ']) {
          if (text.startsWith(word)) text = text.substring(word.length);
        }
        final next = at + 1 < steps.length ? steps[at + 1].keyword : '';
        // 「다시 로그인한 뒤」 는 이어지는 행동과 한 줄이다.
        if (RegExp(r' (?:뒤|후|때|채)$').hasMatch(text) &&
            const {'When', 'And', 'But'}.contains(next)) {
          pending += '$text ';
          continue;
        }
        text = '$pending$text';
        pending = '';
      }
      final closed = closeSentence(text, endings: endings);
      if (closed == null && kind == ReadableKind.action) {
        problems.add('끝말을 맺을 수 없다: $where / $text');
      }
      lines.add(
        ReadableLine(
          kind,
          attachParticles(closed ?? text),
          number: kind == ReadableKind.action ? ++number : null,
        ),
      );
    }
    return lines;
  }

  String plainName(String name) => name.split(' # ').first.trim();

  final name = plainName(feature.name);
  return ReadableFeature(
    name: name,
    title: titleOf(name, feature.comment),
    background: linesOf(feature.background, 'Background'),
    scenarios: [
      for (final scenario in feature.scenarios)
        ReadableScenario(
          name: plainName(scenario.name),
          title: titleOf(plainName(scenario.name), scenario.comment),
          tags: scenario.tags,
          lines: linesOf(scenario.steps, plainName(scenario.name)),
          examples: [for (final row in scenario.examples) clean(row)],
        ),
    ],
    problems: problems,
  );
}
