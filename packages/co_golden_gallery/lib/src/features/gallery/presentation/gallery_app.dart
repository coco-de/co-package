// Internal gallery feature types.
// ignore_for_file: public_member_api_docs

import 'dart:async';

import 'package:coui_web/coui_web.dart';

import '../application/gallery_cubit.dart';
import '../application/viewer_cubit.dart';
import '../data/gallery_page_data.dart';
import 'gallery_view.dart';
import 'viewer_dialog.dart';

class GalleryApp extends StatefulComponent {
  const GalleryApp({
    required this.data,
    this.initialTheme = CoreThemeMode.dark,
    this.saveTheme,
    this.focus,
    super.key,
  });

  final GalleryPageData data;
  final CoreThemeMode initialTheme;
  final void Function(CoreThemeMode)? saveTheme;
  final void Function(String)? focus;

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  late final GalleryCubit _gallery = GalleryCubit(
    theme: component.initialTheme,
  );
  final _viewer = ViewerCubit();
  late final void Function() _unsubscribe;
  int? _opener;

  @override
  void initState() {
    super.initState();
    var previous = _gallery.stateValue;
    _unsubscribe = _gallery.state.subscribe((state) {
      if (state == previous) return;
      previous = state;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _unsubscribe();
    unawaited(_gallery.close());
    unawaited(_viewer.close());
    super.dispose();
  }

  void _show(int index) {
    final design = component.data.previews[index]['design'] as JsonObject?;
    _viewer.open(index, switch (design?['status']) {
      null => CompareMode.render,
      'sizeMismatch' => CompareMode.split,
      _ => CompareMode.overlay,
    });
  }

  void _open(int index) {
    _opener = index;
    _show(index);
    component.focus?.call('viewer-close');
  }

  void _close() {
    _viewer.closePreview();
    if (_opener case final opener?) component.focus?.call('shot-$opener');
    _opener = null;
  }

  @override
  Component build(BuildContext context) {
    final filters = _gallery.stateValue;
    final view = GalleryView(
      data: component.data,
      filters: filters,
      cubit: _gallery,
      onOpen: _open,
      onTheme: (mode) {
        _gallery.update(theme: mode);
        component.saveTheme?.call(mode);
      },
    );
    return Component.fragment([
      Document.html(attributes: {'data-theme': filters.theme.name}),
      CoUIWeb(
        themeMode: filters.theme,
        theme: ThemeData.coui,
        locale: const Locale('ko'),
        supportedLocales: const [Locale('ko')],
        disableBrowserContextMenu: false,
        enableScrollInterception: false,
        enableThemeAnimation: false,
        child: Component.fragment([
          view,
          ViewerDialog(
            cubit: _viewer,
            previews: component.data.previews,
            onClose: _close,
            onStep: (delta) {
              final previews = view.visiblePreviews;
              if (previews.isEmpty) return;
              final current = previews.indexOf(_viewer.stateValue.index ?? -1);
              _show(previews[(current + delta) % previews.length]);
            },
          ),
        ]),
      ),
    ]);
  }
}
