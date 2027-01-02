/// 이어지는 한글 문장을 맺고, 따옴표 뒤 조사를 받침에 맞춘다.
library;

/// 규칙으로 바꿀 수 없는 끝말 — 불규칙 활용과 「-아/어」 연결형.
const _irregular = {
  '물으면': '묻는다',
  '물은': '묻는다',
  '들으면': '듣는다',
  '들은': '듣는다',
  '걸으면': '걷는다',
  '걸은': '걷는다',
  '도우면': '돕는다',
  '주우면': '줍는다',
  '누우면': '눕는다',
  '눌러': '누른다',
  '눌렀는데': '누른다',
  '눌렀다가': '누른다',
  '펼쳐': '펼친다',
  '돌아와': '돌아온다',
  '못하는데': '못한다',
  '읽다가': '읽는다',
};

/// 「-ㄴ다」 를 붙이지 않는 어간.
final _adjective = RegExp(
  '(?:있|없|같|싶|많|좋|작|높|낮|아니|다르|크|필요하|가능하|불가능하)'
  r'$',
);

/// 「이」 로 끝나는 동사 어간. 여기 없으면 「목록이면」 같은 서술격 조사일 수 있다.
final _verbWithI = RegExp(
  '(?:보이|쓰이|쌓이|모이|줄이|높이|붙이|움직이|섞이|놓이|먹이|들이|기울이|끓이|속이)'
  r'$',
);

/// 「고」 로 끝나지만 이어지는 끝말이 아닌 낱말.
final _nounWithGo = RegExp(
  r'(?:^|[ "])\S*(?:경고|재고|광고|창고|신고|최고|사고|로고|참고|권고|예고)$',
);

int _final(String syllable) => (syllable.codeUnitAt(0) - 0xAC00) % 28;

String _withFinal(String syllable, int index) =>
    String.fromCharCode(syllable.codeUnitAt(0) - _final(syllable) + index);

bool _isHangul(String text) =>
    text.isNotEmpty &&
    text.codeUnitAt(0) >= 0xAC00 &&
    text.codeUnitAt(0) <= 0xD7A3;

const _n = 4; // 받침 ㄴ
const _l = 8; // 받침 ㄹ
const _s = 19; // 받침 ㅅ

String _last(String text) => text.substring(text.length - 1);

String _cut(String text, [int count = 1]) =>
    text.substring(0, text.length - count);

/// 어간 → 평서문: 「누르」 → 「누른다」, 「적」 → 「적는다」, 「열」 → 「연다」.
String _plain(String stem) {
  if (_adjective.hasMatch(stem)) return '$stem다';
  final last = _last(stem);
  final index = _final(last);
  return index == 0 || index == _l
      ? '${_cut(stem)}${_withFinal(last, _n)}다'
      : '$stem는다';
}

/// 이어지는 끝말을 맺는다: 「누르면」 · 「누르고」 → 「누른다」.
///
/// 이미 맺은 문장은 그대로 돌려준다. 바꾸는 법을 모르면 추측하지 않고 `null` 이다.
/// [endings] 는 마지막 낱말을 바꿀 말로 잇는 표이고, 기본 규칙보다 먼저 본다.
String? closeSentence(String text, {Map<String, String> endings = const {}}) {
  final space = text.lastIndexOf(' ');
  final head = text.substring(0, space + 1);
  final word = text.substring(space + 1);
  final known = endings[word] ?? _irregular[word];
  if (known != null) return '$head$known';
  if (RegExp(r'다[.)]?$').hasMatch(text)) return text;

  if ((word == '뒤' || word == '후' || word == '때') && head.isNotEmpty) {
    return _closeClause(head.trimRight(), endings);
  }
  if (word.length < 2) return null;
  final before = word.substring(word.length - 2, word.length - 1);
  if (!_isHangul(before)) return null;
  final ending = _last(word);
  if (ending != '면' && ending != '고') return null;
  if (_nounWithGo.hasMatch(text)) return null;

  final stem = _cut(text);
  if (ending == '면' && before == '으') {
    final root = _cut(stem);
    if (root.isEmpty || !_isHangul(_last(root))) return null;
    // 「지으면」 — 모음 뒤의 「으」 는 ㅅ 이 떨어진 자리다.
    return _final(_last(root)) == 0
        ? '${_cut(root)}${_withFinal(_last(root), _s)}는다'
        : _plain(root);
  }
  if (before == '이' && !_verbWithI.hasMatch(stem)) return null;
  return _plain(stem);
}

/// 「답할 때」 · 「로그인한 뒤」 · 「적은 뒤」 의 꾸밈말을 맺는다.
String? _closeClause(String clause, Map<String, String> endings) {
  final space = clause.lastIndexOf(' ');
  final word = clause.substring(space + 1);
  final known = endings[word] ?? _irregular[word];
  if (known != null) return '${clause.substring(0, space + 1)}$known';
  final last = _last(clause);
  if (!_isHangul(last)) return null;
  if ((last == '은' || last == '을') && word.length > 1) {
    return _plain(_cut(clause));
  }
  final index = _final(last);
  if (index != _n && index != _l) return null;
  final stem = '${_cut(clause)}${_withFinal(last, 0)}';
  return _plain(stem);
}

const _pairs = {
  '을': '을를',
  '를': '을를',
  '이': '이가',
  '가': '이가',
  '은': '은는',
  '는': '은는',
  '과': '과와',
  '와': '과와',
};

final _quoted = RegExp(
  '"([^"]*)" (으로|로|에서|에|의|도|[을를이가은는과와])'
  r'(?=[ ,.)]|$)',
);

/// 따옴표 뒤 조사를 붙이고 앞말 받침에 맞춘다: `"보기" 을` → `"보기"를`.
///
/// 한글로 끝나지 않는 말(`"main.dart" 를`)은 읽는 법을 알 수 없어 붙이기만 한다.
String attachParticles(String text) => text.replaceAllMapped(_quoted, (match) {
  final word = match[1]!;
  var particle = match[2]!;
  final letters = word.replaceFirst(RegExp(r'[^가-힣A-Za-z0-9]+$'), '');
  if (letters.isNotEmpty && _isHangul(_last(letters))) {
    final index = _final(_last(letters));
    final pair = _pairs[particle];
    if (pair != null) {
      particle = index == 0 ? pair.substring(1) : pair.substring(0, 1);
    } else if (particle == '으로' || particle == '로') {
      particle = index == 0 || index == _l ? '로' : '으로';
    }
  }
  return '"$word"$particle';
});
