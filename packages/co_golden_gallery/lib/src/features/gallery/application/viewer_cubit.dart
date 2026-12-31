// Internal gallery feature types.
// ignore_for_file: public_member_api_docs

import 'package:bloc_signals/bloc_signals.dart';

enum CompareMode {
  render('실제 구현'),
  reference('디자인 원본'),
  overlay('겹쳐 보기'),
  split('좌우 비교'),
  tolerant('허용 오차 차이'),
  diff('RGBA 차이 이미지');

  const CompareMode(this.label);

  final String label;
}

enum MarkKind { finding, region }

typedef ViewerSelection = ({MarkKind kind, int index});

/// `target` is the version label the capture is compared with, or null for
/// the design reference.
typedef ViewerState = ({
  int? index,
  String? target,
  CompareMode mode,
  double opacity,
  bool showRegions,
  ViewerSelection? selection,
});

class ViewerCubit extends CubitSignal<ViewerState> {
  ViewerCubit()
    : super(
        initialState: (
          index: null,
          target: null,
          mode: CompareMode.render,
          opacity: 50,
          showRegions: false,
          selection: null,
        ),
      );

  void open(int index, CompareMode mode, {String? target}) => emit((
    index: index,
    target: target,
    mode: mode,
    opacity: 50,
    showRegions: stateValue.showRegions,
    selection: null,
  ));

  void closePreview() => emit((
    index: null,
    target: stateValue.target,
    mode: CompareMode.render,
    opacity: 50,
    showRegions: stateValue.showRegions,
    selection: null,
  ));

  void compare(CompareMode mode) => update(mode: mode);

  void update({
    CompareMode? mode,
    double? opacity,
    bool? showRegions,
    ViewerSelection? selection,
  }) {
    final state = stateValue;
    emit((
      index: state.index,
      target: state.target,
      mode: mode ?? state.mode,
      opacity: opacity ?? state.opacity,
      showRegions: showRegions ?? state.showRegions,
      selection: selection ?? state.selection,
    ));
  }
}
