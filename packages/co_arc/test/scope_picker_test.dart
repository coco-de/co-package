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
      final loadOrgs = key(KeyCode.rune, 'g')!;
      if (org) {
        send((await loadOrgs())!);
      } else {
        final loadRepos = key(KeyCode.tab)!;
        send((await loadRepos())!);
        send((await loadOrgs())!); // 탭을 바꾸기 전 보낸 요청의 늦은 응답
      }
      send(PasteMsg(org ? 'OTHER' : 'MOBILE'));
      key(KeyCode.down);
      final target = org ? 'other-org' : 'other-org/mobile';
      expect(model.view().content, contains('▶ $target'));
      withTempConfig(() => key(KeyCode.enter));
      expect(model.scope.name, target);
      expect(model.scope.isOrg, org);
      expect(
        jsonDecode(config.readAsStringSync())['scope'],
        model.scope.toJson(),
      );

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
    send(PasteMsg('team/private-repo'));
    withTempConfig(() => key(KeyCode.enter));
    expect(model.scope.apiBase, 'repos/team/private-repo');
  });
}
