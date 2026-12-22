import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:co_arc/co_arc.dart';
import 'package:dart_tui/dart_tui.dart';
import 'package:test/test.dart';

void main() {
  late Directory tmp;
  late File config;
  late AppModel model;

  Cmd? send(Msg message) {
    final (next, cmd) = model.update(message);
    model = next as AppModel;
    return cmd;
  }

  Cmd? key(KeyCode code, [String text = '']) =>
      send(KeyPressMsg(TeaKey(code: code, text: text)));

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('coarc-scope');
    config = File('${tmp.path}/tui.json');
    final gh = File('${tmp.path}/gh')
      ..writeAsStringSync(r'''#!/bin/sh
case "$*" in
  'api --paginate user/orgs?per_page=100 --jq .[].login')
    printf '%s\n' other-org sample-org ;;
  'api --paginate user/repos?per_page=100 --jq .[].full_name')
    printf '%s\n' team/docs other-org/mobile other-org/web ;;
  *) exit 1 ;;
esac
''');
    await Process.run('chmod', ['+x', gh.path]);
    model = AppModel(
      scope: const Scope.org('original'),
      local: LocalRunner(dir: tmp.path, root: tmp.path),
      gh: GhClient(executable: gh.path),
    );
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  // 설정 저장만 임시 파일로 돌리고 번들 스크립트와 .runner는 그대로 읽는다.
  T withTempConfig<T>(T Function() run) => IOOverrides.runZoned(
    run,
    createFile: (path) => path.endsWith('/.config/co-arc/tui.json')
        ? config
        : Zone.root.run(() => File(path)),
  );

  for (final org in [true, false]) {
    test('${org ? "조직" : "저장소"} 선택 후 러너 등록 인자를 구성한다', () async {
      final target = org ? 'other-org' : 'other-org/mobile';
      if (org) {
        final load = key(KeyCode.rune, 'g')!;
        send((await load())!);
        send(PasteMsg('OTHER'));
        key(KeyCode.down);
        withTempConfig(() => key(KeyCode.enter));
        expect(
          jsonDecode(config.readAsStringSync())['scope'],
          model.scope.toJson(),
        );
      } else {
        model = model.copyWith(scope: Scope.repo(target));
      }
      expect(model.scope.name, target);
      final occupied = Directory('${tmp.path}/builder')..createSync();
      File('${occupied.path}/.runner').writeAsStringSync(
        jsonEncode({
          'agentName': 'builder',
          'gitHubUrl': 'https://github.com/original',
        }),
      );
      key(KeyCode.rune, 'A');
      send(PasteMsg('builder flutter'));
      final register = withTempConfig(() => key(KeyCode.enter))!;
      final exec = await register() as ExecMsg;
      expect(exec.args, [
        org ? '--org' : '--repo',
        target,
        '--dir',
        '${tmp.path}/builder-2',
        '--name',
        'builder-2',
        '--labels',
        'flutter',
      ]);
    });
  }

  test('현재 대상이 저장소여도 g는 조직만 조회하고 owner/repo 입력을 거부한다', () async {
    model = model.copyWith(scope: const Scope.repo('team/docs'));
    final load = key(KeyCode.rune, 'g')!;
    send((await load())!);
    expect(model.view().content, contains('조직 선택'));
    expect(model.view().content, contains('other-org'));
    expect(model.view().content, isNot(contains('Tab 전환')));
    expect(key(KeyCode.tab), isNull);
    send(PasteMsg('other-org/mobile'));
    expect(key(KeyCode.enter), isNull);
    expect(model.scope.name, 'team/docs');
    expect(config.existsSync(), isFalse);
  });

  for (final exitCode in [0, 1]) {
    test('체크한 같은 조직 저장소를 순서대로 등록한다 (첫 등록 exit $exitCode)', () async {
      final loadOrgs = key(KeyCode.rune, 'a')!;
      send(PasteMsg('other-org'));
      final loadRepos = key(KeyCode.tab)!;
      send((await loadRepos())!);
      send((await loadOrgs())!); // 이전 탭의 늦은 응답
      expect(model.view().content, isNot(contains('team/docs')));
      key(KeyCode.down);
      key(KeyCode.space); // mobile
      key(KeyCode.space); // 해제
      key(KeyCode.space); // 다시 체크
      send(PasteMsg('web')); // 검색을 바꿔도 앞서 체크한 저장소 유지
      key(KeyCode.down);
      key(KeyCode.space); // web
      expect(model.view().content, contains('2개 선택'));
      final start = key(KeyCode.enter)!;
      final first = await start() as ExecMsg;
      expect(first.args.take(2), ['--repo', 'other-org/mobile']);
      final continuation = withTempConfig(
        () => send(first.onExit!(exitCode)!),
      )!;
      if (exitCode != 0) {
        expect(model.log.last, contains('미실행: other-org/web'));
        expect(await continuation(), isNot(isA<ExecMsg>()));
        return;
      }
      final second = await continuation() as ExecMsg;
      expect(second.args.take(2), ['--repo', 'other-org/web']);
      withTempConfig(() => send(second.onExit!(0)!));
      expect(model.log, contains('repo other-org/mobile 등록 완료'));
      expect(model.log, contains('repo other-org/web 등록 완료'));
    });
  }

  test('다른 조직 직접 입력 차단, 취소 후 체크 초기화', () async {
    model = model.copyWith(scope: const Scope.org('other-org'));
    key(KeyCode.rune, 'a');
    final load = key(KeyCode.tab)!;
    send((await load())!);
    send(PasteMsg('team/docs'));
    expect(key(KeyCode.enter), isNull);
    key(KeyCode.escape);
    key(KeyCode.rune, 'a');
    final again = key(KeyCode.tab)!;
    send((await again())!);
    key(KeyCode.down);
    key(KeyCode.space);
    expect(model.checkedRepos, hasLength(1));
    key(KeyCode.escape);
    expect(model.checkedRepos, isEmpty);
    expect(config.existsSync(), isFalse);
  });

  test('등록 실패로 정리한 디렉토리를 추적 설정에 저장하지 않는다', () async {
    for (final code in [1, 0]) {
      key(KeyCode.rune, 'a');
      final start = withTempConfig(() => key(KeyCode.enter))!;
      final exec = await start() as ExecMsg;
      withTempConfig(() => send(exec.onExit!(code)!));
      final expectedDir = code == 0
          ? exec.args[exec.args.indexOf('--dir') + 1]
          : tmp.path;
      expect(model.local.dir, expectedDir);
      expect(jsonDecode(config.readAsStringSync())['runnerDir'], expectedDir);
    }
  });

  test('a에서 현재 조직을 바로 확정하거나 다른 조직을 선택해 등록한다', () async {
    for (final name in ['original', 'other-org']) {
      final load = key(KeyCode.rune, 'a')!;
      send((await load())!);
      if (name != 'original') {
        send(PasteMsg('other'));
        key(KeyCode.down);
      }
      final register = withTempConfig(() => key(KeyCode.enter))!;
      expect((await register() as ExecMsg).args.take(2), ['--org', name]);
      expect(model.scope.name, name);
    }
  });

  test('a에서 Tab으로 저장소를 고르거나 직접 입력하고 Esc로 취소한다', () async {
    key(KeyCode.rune, 'a');
    final loadRepos = key(KeyCode.tab)!;
    send((await loadRepos())!);
    send(PasteMsg('team/'));
    expect(key(KeyCode.enter), isNull);
    key(KeyCode.escape);
    expect(model.scope.name, 'original');
    expect(config.existsSync(), isFalse);

    key(KeyCode.rune, 'a');
    key(KeyCode.tab);
    send(PasteMsg('original/private'));
    final register = withTempConfig(() => key(KeyCode.enter))!;
    expect((await register() as ExecMsg).args.take(2), [
      '--repo',
      'original/private',
    ]);
  });

  for (final current in ['other-org', 'other-org/mobile']) {
    test('현재 대상이 $current일 때 저장소를 고르지 않으면 조직 전체로 등록한다', () async {
      model = model.copyWith(scope: Scope.parse(current));
      var load = key(KeyCode.rune, 'a')!;
      if (model.scope.isOrg) load = key(KeyCode.tab)!;
      send((await load())!);
      expect(model.view().content, contains('org other-org (조직 전체)'));

      // 체크를 모두 풀고 검색칸으로 돌아와도 미선택으로 본다.
      key(KeyCode.down);
      expect(model.view().content, contains('repo other-org/mobile'));
      expect(model.view().content, isNot(contains('조직 전체')));
      key(KeyCode.space);
      key(KeyCode.space);
      key(KeyCode.up);

      // 검색어만 입력한 상태는 대상이 확정되지 않았으므로 등록하지 않는다.
      send(PasteMsg('mob'));
      expect(key(KeyCode.enter), isNull);
      for (var i = 0; i < 3; i++) {
        key(KeyCode.backspace);
      }

      final register = withTempConfig(() => key(KeyCode.enter))!;
      expect((await register() as ExecMsg).args.take(2), [
        '--org',
        'other-org',
      ]);
      expect(model.scope.apiBase, 'orgs/other-org');
    });
  }

  test('조직 조회 403 화면에서 a로 저장소 러너를 등록한다', () async {
    model = model.copyWith(
      scope: const Scope.org('other-org'),
      error: 'gh: Forbidden (HTTP 403)',
    );
    expect(model.view().content, contains('a로 저장소'));
    final load = key(KeyCode.rune, 'a')!;
    send((await load())!);
    expect(model.view().content, contains('[저장소]'));
    send(PasteMsg('MOBILE'));
    key(KeyCode.down);
    final register = withTempConfig(() => key(KeyCode.enter))!;
    expect((await register() as ExecMsg).args.take(2), [
      '--repo',
      'other-org/mobile',
    ]);
    expect(model.scope.apiBase, 'repos/other-org/mobile');
    expect(model.error, isNull);
  });

  test('조회 실패 후에도 직접 입력하거나 취소할 수 있다', () async {
    File('${tmp.path}/gh').deleteSync();
    final load = key(KeyCode.rune, 'g')!;
    send((await load())!);
    expect(model.view().content, contains('목록 조회 실패'));
    send(PasteMsg('team/private-repo'));
    key(KeyCode.escape);
    expect(model.scope.name, 'original');
    expect(config.existsSync(), isFalse);

    key(KeyCode.rune, 'g');
    send(PasteMsg('team'));
    withTempConfig(() => key(KeyCode.enter));
    expect(model.scope.apiBase, 'orgs/team');
  });
}
