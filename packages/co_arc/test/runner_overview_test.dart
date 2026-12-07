import 'dart:io';

import 'package:co_arc/co_arc.dart';
import 'package:dart_tui/dart_tui.dart';
import 'package:test/test.dart';

void main() {
  const org = Scope.org('Team');
  const orgPath = 'orgs/Team/actions/runners';
  const repoPath = 'repos/team/app/actions/runners';
  const runner =
      '{"id":7,"name":"mac","labels":[{"type":"custom","name":"ios"}]}';
  late Directory tmp;
  late GhClient gh;
  late AppModel model;

  void reply(String path, String content, {bool fail = false}) {
    File('${tmp.path}/$path${fail ? '.error' : ''}')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  Cmd? send(Msg msg) {
    final (next, cmd) = model.update(msg);
    model = next as AppModel;
    return cmd;
  }

  Cmd? key(String text) =>
      send(KeyPressMsg(TeaKey(code: KeyCode.rune, text: text)));

  Future<void> refresh() async {
    final batch = await key('r')!() as BatchMsg;
    send((await batch.cmds.first())!);
  }

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('coarc-overview');
    final executable = File('${tmp.path}/gh')
      ..writeAsStringSync(r'''#!/bin/sh
cd "$(dirname "$0")" || exit 1
if [ "$2" = "-X" ]; then
  echo "$3 $4" >> mutations
  exit 0
fi
[ "$2" = "--paginate" ] && [ "$4" = "--jq" ] || exit 2
path=${3%\?per_page=100}
[ "$path" != "$3" ] || exit 2
if [ -f "$path.error" ]; then
  cat "$path.error" >&2
  exit 1
fi
cat "$path"
''');
    await Process.run('chmod', ['+x', executable.path]);
    gh = GhClient(executable: executable.path);
    model = AppModel(
      scope: org,
      gh: gh,
      loading: false,
      local: LocalRunner(dir: tmp.path, root: tmp.path),
    );
    reply(
      'user/repos',
      'team/app\nTeam/blocked\nteam/empty\nteam-other/unrelated\nteam/app\n',
    );
    reply(orgPath, runner);
    reply(repoPath, runner);
    reply('repos/Team/blocked/actions/runners', 'HTTP 404', fail: true);
    reply('repos/team/empty/actions/runners', '');
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('조직과 저장소에 같은 이름과 ID가 있어도 출처와 조작 대상을 구별한다', () async {
    await refresh();
    expect(model.error, isNull);
    expect(model.runners.map((r) => r.key), [
      'orgs/Team/7',
      'repos/team/app/7',
    ]);
    expect(model.view().content, contains('repo team/app'));
    expect(model.overview!.warning, contains('2/3'));
    reply(
      'mac/.runner',
      '{"agentName":"mac","gitHubUrl":"https://github.com/team/app"}',
    );
    expect(model.selectedLocalDir, isNull);
    final oldLocal = send(KeyPressMsg(const TeaKey(code: KeyCode.down)))!;
    expect(model.selectedLocalDir, '${tmp.path}/mac');
    final repoStatus = (await oldLocal())!;
    send(KeyPressMsg(const TeaKey(code: KeyCode.up)));
    send(repoStatus);
    expect(model.localStatusFor, isNull);
    send(KeyPressMsg(const TeaKey(code: KeyCode.down)));
    key('l');
    send(KeyPressMsg(const TeaKey(code: KeyCode.space)));
    final labels =
        await send(KeyPressMsg(const TeaKey(code: KeyCode.enter)))!()
            as SequenceMsg;
    await labels.cmds.first();
    File('${tmp.path}/mac/.runner').deleteSync();
    key('d');
    final remove = await key('y')!() as SequenceMsg;
    await remove.cmds.first();
    expect(File('${tmp.path}/mutations').readAsLinesSync(), [
      'DELETE $repoPath/7/labels',
      'DELETE $repoPath/7',
    ]);
  });

  test('조직 403은 접근 가능한 저장소와 빈 저장소의 조회를 막지 않는다', () async {
    reply(orgPath, '조직 권한 필요 (HTTP 403)', fail: true);
    await refresh();
    expect(model.error, isNull);
    expect(model.runners.single.source!.name, 'team/app');
    expect(model.view().content, contains('조직 러너 접근 거부'));
    expect(model.overview!.warning, contains('2/3'));
    key('a');
    expect(model.view().content, contains('저장소'));

    reply(repoPath, '');
    final result = await gh.fetchOverview(org);
    expect(result.runners, isEmpty);
    expect(result.orgAccessDenied, isTrue);
  });

  test('조직과 모든 저장소가 실패하면 조회 오류를 유지한다', () async {
    reply(orgPath, 'HTTP 403', fail: true);
    reply('user/repos', 'Team/blocked');
    await expectLater(
      gh.fetchOverview(org),
      throwsA(
        isA<GhFailure>().having(
          (e) => e.message,
          'error',
          contains('HTTP 403'),
        ),
      ),
    );
  });

  test('저장소 열거 실패 시 조직 러너는 보이고 단일 저장소 조회는 독립적이다', () async {
    reply('user/repos', 'HTTP 500', fail: true);
    final result = await gh.fetchOverview(org);
    expect(result.runners.single.source!.label, 'org Team');
    expect(result.warning, contains('HTTP 500'));
    final repo = await gh.fetchOverview(const Scope.repo('team/app'));
    expect(repo.runners.single.source!.label, 'repo team/app');
    expect(repo.warning, isNull);
  });
}
