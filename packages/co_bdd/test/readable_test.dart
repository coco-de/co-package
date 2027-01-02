import 'dart:convert';
import 'dart:io';

import 'package:co_bdd/readable.dart';
import 'package:test/test.dart';

const _checkout = '''
Feature: Checkout # [AC-01] 결제

  Background:
    Given I am signed in # 로그인했다

  # 결제하지 못하면 다시 해 볼 수 있다
  @smoke
  Scenario: A failed payment can be tried again
    Given the cart has one item # 장바구니에 상품이 하나 있고
    When I press {'pay'} # 사용자가 "결제하기" 을 누르고
    And the payment fails # 결제가 실패하면
    Then the page says {'failed'} # 결제하지 못했다고 알려 준다
    But the cart is kept # 장바구니는 그대로다
    When the server is back # 서버가 다시 답할 때
    And I press {'retry'} # 사용자가 "다시 시도" 를 누르면
    Then the payment starts # 결제를 다시 시작한다
    And the app closes # 앱을 닫는다
''';

void main() {
  group('closeSentence', () {
    for (final MapEntry(key: before, value: after) in {
      '누르면': '누른다',
      '메뉴를 열고': '메뉴를 연다',
      '값을 적으면': '값을 적는다',
      '하나를 빼면': '하나를 뺀다',
      '아이를 안으면': '아이를 안는다',
      '이름을 지으면': '이름을 짓는다',
      '지식에 물으면': '지식에 묻는다',
      '설명을 들은 뒤': '설명을 듣는다',
      '앱이 있으면': '앱이 있다',
      '화면이 보이면': '화면이 보인다',
      '서버가 답할 때': '서버가 답한다',
      '앱을 만든 뒤': '앱을 만든다',
      '이메일을 적은 뒤': '이메일을 적는다',
      '글을 읽을 때': '글을 읽는다',
      '앱이 없을 때': '앱이 없다',
      '이미 맺었다': '이미 맺었다',
    }.entries) {
      test('should_close_when_$before', () {
        expect(closeSentence(before), after);
      });
    }

    test('should_not_guess_when_the_ending_is_ambiguous', () {
      for (final text in ['누르니까', '빈 목록이면', '재고', '면', '"T1" 고']) {
        expect(closeSentence(text), isNull, reason: text);
      }
    });

    test('should_use_the_given_ending_when_it_is_added', () {
      expect(closeSentence('빈 목록이면', endings: {'목록이면': '목록이다'}), '빈 목록이다');
    });
  });

  test('should_match_particles_when_the_quoted_word_is_korean', () {
    expect(attachParticles('"보기" 을 누른다'), '"보기"를 누른다');
    expect(attachParticles('"취소" 이 보인다'), '"취소"가 보인다');
    expect(attachParticles('"설정" 로 간다'), '"설정"으로 간다');
    expect(attachParticles('"파일" 으로 간다'), '"파일"로 간다');
    expect(attachParticles('"삭제…" 을 누른다'), '"삭제…"를 누른다');
    expect(attachParticles('"main.dart" 를 연다'), '"main.dart"를 연다');
    expect(attachParticles('"이름" 이라고 한다'), '"이름" 이라고 한다');
  });

  group('readFeature', () {
    ReadableFeature read([String content = _checkout]) => readFeature(
      content,
      hiddenSteps: {'the app closes'},
      strip: [RegExp(r'^\[[^\]]*\]\s*')],
    );

    test('should_number_actions_and_mark_checks_when_steps_are_mixed', () {
      final feature = read();
      expect(feature.problems, isEmpty);
      expect(feature.toMarkdown(), '''
## 결제

**공통**

- 시작: 로그인했다

### 결제하지 못하면 다시 해 볼 수 있다

- 시작: 장바구니에 상품이 하나 있다

1. "결제하기"를 누른다
2. 결제가 실패한다
   - ✓ 결제하지 못했다고 알려 준다
   - ✓ 장바구니는 그대로다
3. 서버가 다시 답할 때 "다시 시도"를 누른다
   - ✓ 결제를 다시 시작한다
''');
      expect(feature.scenarios.single.tags, ['smoke']);
    });

    test('should_keep_a_hidden_step_when_it_is_not_last', () {
      final feature = read('''
Feature: F # 기능
  Scenario: S # 제목
    When the app closes # 앱을 닫으면
    Then it is saved # 저장된다
''');
      expect(feature.scenarios.single.lines.first.text, '앱을 닫는다');
      expect(feature.scenarios.single.name, 'S');
    });

    test('should_report_problems_when_comments_cannot_be_read', () {
      final feature = read('''
Feature: F
  # 빈 줄이 사이에 있으면 제목이 아니다

  Scenario: S
    Given a step
    When I tap # 누르니까
''');
      expect(feature.problems, [
        '제목에 한글 주석이 없다: F',
        '제목에 한글 주석이 없다: S',
        'step 에 한글 주석이 없다: S / a step',
        '끝말을 맺을 수 없다: S / 누르니까',
      ]);
    });

    test('should_list_examples_when_an_outline_has_a_table', () {
      final feature = read('''
Feature: F # 기능
  Scenario Outline: S # 제목
    Then <n> is shown # 값이 보인다
    Examples:
      | n | 뜻 |
      | 1 | 하나 | # 하나일 때
''');
      expect(feature.scenarios.single.examples, ['n · 뜻', '하나일 때']);
    });
  });

  group('command', () {
    late Directory folder;
    setUp(() {
      folder = Directory.systemTemp.createTempSync('co_bdd_readable_');
      File('${folder.path}/a.feature').writeAsStringSync(_checkout);
    });
    tearDown(() => folder.deleteSync(recursive: true));

    ProcessResult run(List<String> arguments) => Process.runSync(
      'dart',
      ['run', 'co_bdd:readable', ...arguments],
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
      runInShell: Platform.isWindows,
    );

    test('should_fail_when_the_document_is_out_of_date', () {
      final output = '${folder.path}/doc/a.json';
      final arguments = ['-f', 'json', '-o', output, folder.path];
      expect(run(arguments).exitCode, 0);
      final json = jsonDecode(File(output).readAsStringSync()) as List;
      expect((json.single as Map)['title'], '[AC-01] 결제');
      expect(run(['--check', ...arguments]).exitCode, 0);

      File(output).writeAsStringSync('old');
      final stale = run(['--check', ...arguments]);
      expect(stale.exitCode, 1);
      expect(stale.stderr, contains('out of date'));
      expect(File(output).readAsStringSync(), 'old');
    });

    test('should_write_nothing_when_a_sentence_cannot_be_read', () {
      File('${folder.path}/b.feature').writeAsStringSync(
        'Feature: F # 기능\n  Scenario: S # 제목\n    When I tap # 누르니까\n',
      );
      final output = '${folder.path}/doc.md';
      final result = run(['-o', output, folder.path]);
      expect(result.exitCode, 1);
      expect(result.stderr, contains('b.feature: 끝말을 맺을 수 없다'));
      expect(File(output).existsSync(), isFalse);
    });
  }, timeout: const Timeout(Duration(minutes: 3)));
}
