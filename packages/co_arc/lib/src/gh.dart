import 'dart:convert';
import 'dart:io';

import 'scope.dart';

/// GitHub에 등록된 self-hosted 러너 한 대의 정보.
final class RunnerInfo {
  const RunnerInfo({
    required this.id,
    required this.name,
    required this.os,
    required this.status,
    required this.busy,
    required this.labels,
    required this.customLabels,
    this.source,
  });

  /// 이 러너를 조회한 조직이나 저장소.
  final Scope? source;
  final int id;
  String get key => source == null ? name : '${source!.apiBase}/$id';
  final String name;
  final String os;

  /// `online` | `offline`
  final String status;
  final bool busy;

  /// 전체 라벨 (read-only 포함, 표시용).
  final List<String> labels;

  /// `type == custom`인 라벨 — 라벨 API로 편집 가능한 유일한 대상.
  final List<String> customLabels;

  bool get online => status == 'online';

  /// GitHub가 부여한 read-only 라벨 (`self-hosted`, OS, 아키텍처 등).
  Set<String> get readOnlyLabels => {
    for (final l in labels)
      if (!customLabels.contains(l)) l,
  };

  factory RunnerInfo.fromJson(Map<String, dynamic> json, {Scope? source}) {
    final labels = <String>[];
    final customLabels = <String>[];
    for (final l in (json['labels'] as List? ?? const [])) {
      if (l is! Map || l['name'] is! String) continue;
      final name = l['name'] as String;
      labels.add(name);
      if (l['type'] == 'custom') customLabels.add(name);
    }
    return RunnerInfo(
      source: source,
      id: json['id'] as int,
      name: json['name'] as String? ?? '?',
      os: json['os'] as String? ?? '?',
      status: json['status'] as String? ?? '?',
      busy: json['busy'] as bool? ?? false,
      labels: labels,
      customLabels: customLabels,
    );
  }
}

/// 러너 라벨 API 경로 (`{org|repo}/actions/runners/{id}/labels`).
String runnerLabelsPath(Scope scope, int id) =>
    '${scope.apiBase}/actions/runners/$id/labels';

/// `gh api`에 라벨 배열 본문을 실어 보내는 `-f labels[]=...` 인자.
List<String> labelFieldArgs(List<String> labels) => [
  for (final l in labels) ...['-f', 'labels[]=$l'],
];

final class GhFailure implements Exception {
  GhFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

final class RunnerOverview {
  const RunnerOverview(
    this.runners, {
    this.repositoryCount = 0,
    this.warning,
    this.orgAccessDenied = false,
  });

  final List<RunnerInfo> runners;
  final int repositoryCount;
  final String? warning;
  final bool orgAccessDenied;
}

/// `gh` CLI를 통한 GitHub Actions runner API 래퍼.
final class GhClient {
  const GhClient({this.executable = 'gh'});

  final String executable;

  Future<ProcessResult> _gh(List<String> args) =>
      Process.run(executable, args, runInShell: false);

  String _errorOf(ProcessResult r) {
    final err = (r.stderr as String).trim();
    final out = (r.stdout as String).trim();
    return err.isNotEmpty ? err : (out.isNotEmpty ? out : 'exit ${r.exitCode}');
  }

  Future<List<String>> fetchScopeNames({required bool organizations}) async {
    final r = await _gh([
      'api',
      '--paginate',
      organizations ? 'user/orgs?per_page=100' : 'user/repos?per_page=100',
      '--jq',
      organizations ? '.[].login' : '.[].full_name',
    ]);
    if (r.exitCode != 0) throw GhFailure(_errorOf(r));
    return const LineSplitter().convert(r.stdout as String)..sort();
  }

  Future<List<String>> repositoryNames(String owner) async {
    final prefix = '${owner.toLowerCase()}/';
    final names = await fetchScopeNames(organizations: false);
    return names
        .where((name) => name.toLowerCase().startsWith(prefix))
        .toSet()
        .toList();
  }

  Future<List<RunnerInfo>> fetchRunners(Scope scope) async {
    final r = await _gh([
      'api',
      '--paginate',
      '${scope.apiBase}/actions/runners?per_page=100',
      '--jq',
      '.runners[] | @json',
    ]);
    if (r.exitCode != 0) throw GhFailure(_errorOf(r));
    return [
      for (final line in const LineSplitter().convert(r.stdout as String))
        RunnerInfo.fromJson(
          jsonDecode(line) as Map<String, dynamic>,
          source: scope,
        ),
    ]..sort(_compareRunners);
  }

  static int _compareRunners(RunnerInfo a, RunnerInfo b) {
    final byName = a.name.compareTo(b.name);
    return byName == 0 ? a.key.compareTo(b.key) : byName;
  }

  Future<RunnerOverview> fetchOverview(Scope scope) async {
    if (!scope.isOrg) return RunnerOverview(await fetchRunners(scope));

    final runners = <RunnerInfo>[];
    final issues = <String>[];
    GhFailure? orgError;
    try {
      runners.addAll(await fetchRunners(scope));
    } on GhFailure catch (e) {
      orgError = e;
      issues.add(
        e.message.contains('HTTP 403') ? '조직 러너 접근 거부' : '조직 러너 조회 실패: $e',
      );
    }

    List<String> repos;
    try {
      repos = await repositoryNames(scope.name);
    } on GhFailure catch (e) {
      if (orgError != null) throw GhFailure('조직 러너: $orgError\n저장소 목록: $e');
      return RunnerOverview(runners, warning: '저장소 목록 조회 실패: $e');
    }

    final failed = <String, String>{};
    // 저장소가 많은 조직에서도 동시에 실행하는 gh 프로세스 수를 제한한다.
    const batchSize = 4;
    for (var i = 0; i < repos.length; i += batchSize) {
      await Future.wait(
        repos.skip(i).take(batchSize).map((repo) async {
          try {
            runners.addAll(await fetchRunners(Scope.repo(repo)));
          } on GhFailure catch (e) {
            failed[repo] = e.message;
          }
        }),
      );
    }
    if (orgError != null && failed.length == repos.length) {
      throw GhFailure(
        '조직 러너: $orgError\n조회 가능한 저장소 러너 목록이 없습니다. '
        '(저장소 ${repos.length}개 확인)${failed.isEmpty ? '' : '\n${failed.keys.first}: ${failed.values.first}'}',
      );
    }
    if (failed.isNotEmpty || orgError != null) {
      issues.add('저장소 ${repos.length - failed.length}/${repos.length}개 조회');
    }
    runners.sort(_compareRunners);
    return RunnerOverview(
      runners,
      repositoryCount: repos.length,
      warning: issues.isEmpty ? null : issues.join(' · '),
      orgAccessDenied: orgError?.message.contains('HTTP 403') ?? false,
    );
  }

  /// GitHub 쪽 러너 등록 삭제. 온라인 상태면 GitHub가 422로 거부한다.
  Future<void> deleteRunner(Scope scope, int id) async {
    final r = await _gh([
      'api',
      '-X',
      'DELETE',
      '${scope.apiBase}/actions/runners/$id',
    ]);
    if (r.exitCode != 0) throw GhFailure(_errorOf(r));
  }

  /// 커스텀 라벨 전체 교체. 빈 리스트면 커스텀 라벨 전체 삭제.
  /// (read-only 라벨은 GitHub가 항상 유지한다.)
  Future<void> setRunnerLabels(Scope scope, int id, List<String> labels) async {
    final r = await _gh(
      labels.isEmpty
          ? ['api', '-X', 'DELETE', runnerLabelsPath(scope, id)]
          : [
              'api',
              '-X',
              'PUT',
              runnerLabelsPath(scope, id),
              ...labelFieldArgs(labels),
            ],
    );
    if (r.exitCode != 0) throw GhFailure(_errorOf(r));
  }
}
