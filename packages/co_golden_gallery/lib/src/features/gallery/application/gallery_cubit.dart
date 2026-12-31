// Internal gallery feature types.
// ignore_for_file: public_member_api_docs

import 'package:bloc_signals/bloc_signals.dart';
import 'package:coui_web/coui_web.dart' show CoreThemeMode;

import '../../../model.dart';

enum GalleryAxis { suite, device, theme, locale }

typedef GalleryFilters = ({
  String query,
  Map<GalleryAxis, String> axes,
  bool failedOnly,
  bool designOnly,
  bool changedOnly,
  String? baseline,
  CoreThemeMode theme,
});

class GalleryCubit extends CubitSignal<GalleryFilters> {
  GalleryCubit({CoreThemeMode theme = CoreThemeMode.dark, String? baseline})
    : super(
        initialState: (
          query: '',
          axes: const {},
          failedOnly: false,
          designOnly: false,
          changedOnly: false,
          baseline: baseline,
          theme: theme,
        ),
      );

  void update({
    String? query,
    GalleryAxis? axis,
    String? value,
    bool? failedOnly,
    bool? designOnly,
    bool? changedOnly,
    String? baseline,
    CoreThemeMode? theme,
  }) {
    final state = stateValue;
    emit((
      query: query ?? state.query,
      axes: axis == null ? state.axes : {...state.axes, axis: value ?? ''},
      failedOnly: failedOnly ?? state.failedOnly,
      designOnly: designOnly ?? state.designOnly,
      changedOnly: changedOnly ?? state.changedOnly,
      baseline: baseline ?? state.baseline,
      theme: theme ?? state.theme,
    ));
  }
}

bool matchesAxis(GalleryFilters filters, GalleryAxis axis, String? value) {
  final choice = filters.axes[axis] ?? '';
  return choice.isEmpty || choice == value;
}

bool matchesScenario(GalleryFilters filters, GalleryScenario scenario) =>
    matchesAxis(filters, GalleryAxis.suite, scenario.suite) &&
    [
      scenario.suite,
      scenario.name,
      scenario.description ?? '',
      for (final image in scenario.images) image.name,
    ].join(' ').toLowerCase().contains(filters.query.trim().toLowerCase());

bool matchesVariant(GalleryFilters filters, GalleryImage image) =>
    matchesAxis(filters, GalleryAxis.device, image.device) &&
    matchesAxis(filters, GalleryAxis.theme, image.theme) &&
    matchesAxis(filters, GalleryAxis.locale, image.locale);

bool matchesStatus(
  GalleryFilters filters,
  GalleryImage image, {
  bool includeDesign = true,
}) =>
    (!filters.failedOnly || image.status == GalleryStatus.failed) &&
    (!filters.changedOnly ||
        (image.versions[filters.baseline]?.hasChange ?? false)) &&
    (!includeDesign ||
        !filters.designOnly ||
        image.designComparison?.hasDifference == true);
