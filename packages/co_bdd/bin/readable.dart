import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:co_bdd/readable.dart';

/// `dart run co_bdd:readable [옵션] <.feature 또는 폴더>…`
void main(List<String> arguments) {
  final parser = ArgParser()
    ..addOption(
      'format',
      abbr: 'f',
      allowed: ['markdown', 'json'],
      defaultsTo: 'markdown',
    )
    ..addOption('output', abbr: 'o', help: 'Write to this file, not stdout.')
    ..addFlag(
      'check',
      negatable: false,
      help: 'Fail when --output is missing or out of date. Writes nothing.',
    )
    ..addMultiOption(
      'hide',
      splitCommas: false,
      help: 'Step text to leave out at the end of a scenario.',
    )
    ..addMultiOption(
      'strip',
      splitCommas: false,
      help: 'Regular expression to remove from comments.',
    )
    ..addMultiOption(
      'ending',
      splitCommas: false,
      help: 'Extra sentence ending, as from=to.',
    )
    ..addFlag('help', abbr: 'h', negatable: false);

  final ArgResults options;
  final List<RegExp> strip;
  try {
    options = parser.parse(arguments);
    strip = [for (final p in options.multiOption('strip')) RegExp(p)];
  } on FormatException catch (error) {
    _fail('${error.message}\n\n${parser.usage}', 64);
  }
  if (options.flag('help') || options.rest.isEmpty) {
    stdout.writeln(
      'dart run co_bdd:readable [options] <file-or-folder>...\n'
      '${parser.usage}',
    );
    exitCode = options.flag('help') ? 0 : 64;
    return;
  }
  final endings = <String, String>{};
  for (final pair in options.multiOption('ending')) {
    final at = pair.indexOf('=');
    if (at < 1) _fail('--ending needs from=to: $pair', 64);
    endings[pair.substring(0, at)] = pair.substring(at + 1);
  }
  final output = options.option('output');
  final check = options.flag('check');
  if (check && output == null) _fail('--check needs --output.', 64);

  final problems = <String>[];
  final features = <(String, ReadableFeature)>[];
  for (final path in _featurePaths(options.rest)) {
    final feature = readFeature(
      File(path).readAsStringSync(),
      hiddenSteps: options.multiOption('hide').toSet(),
      strip: strip,
      endings: endings,
    );
    features.add((path, feature));
    problems.addAll(feature.problems.map((problem) => '$path: $problem'));
  }
  if (features.isEmpty) _fail('No .feature files found.', 1);
  if (problems.isNotEmpty) _fail(problems.join('\n'), 1);

  final text = options.option('format') == 'json'
      ? '${const JsonEncoder.withIndent('  ').convert([
          for (final (path, feature) in features) {'path': path, ...feature.toJson()},
        ])}\n'
      : features
            .map((entry) => '<!-- ${entry.$1} -->\n${entry.$2.toMarkdown()}')
            .join('\n');
  if (output == null) {
    stdout.write(text);
    return;
  }
  final file = File(output);
  if (!check) {
    file
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(text);
  } else if (!file.existsSync() || file.readAsStringSync() != text) {
    _fail('$output is out of date. Run again without --check.', 1);
  }
}

/// 폴더는 안의 `.feature` 를 모두 편다. 어느 컴퓨터에서나 같은 차례 · 같은 구분자다.
List<String> _featurePaths(List<String> inputs) {
  final paths = <String>{};
  for (final input in inputs) {
    if (FileSystemEntity.isDirectorySync(input)) {
      paths.addAll(
        Directory(input)
            .listSync(recursive: true, followLinks: false)
            .whereType<File>()
            .map((file) => file.path)
            .where((path) => path.endsWith('.feature')),
      );
    } else if (File(input).existsSync()) {
      paths.add(input);
    } else {
      _fail('Not found: $input', 1);
    }
  }
  return [for (final path in paths) path.replaceAll(r'\', '/')]..sort();
}

Never _fail(String message, int code) {
  stderr.writeln(message);
  exit(code);
}
