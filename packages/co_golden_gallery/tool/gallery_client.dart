import 'dart:async';
import 'dart:convert';

import 'package:co_golden_gallery/src/features/gallery/data/gallery_page_data.dart';
import 'package:co_golden_gallery/src/features/gallery/presentation/gallery_app.dart';
import 'package:coui_web/coui_web.dart' show CoreThemeMode;
import 'package:jaspr/client.dart' as jaspr;
import 'package:universal_web/web.dart' as web;

const _themeKey = 'co-golden-theme';

void main() {
  final data =
      jsonDecode(web.document.getElementById('gallery-page-data')!.textContent!)
          as JsonObject;
  final previews =
      (jsonDecode(web.document.getElementById('gallery-data')!.textContent!)
              as List)
          .cast<JsonObject>();
  jaspr.Jaspr.initializeApp();
  jaspr.runApp(
    GalleryApp(
      data: GalleryPageData.fromJson(data, previews),
      initialTheme: _loadTheme(),
      saveTheme: _saveTheme,
      focus: _focusWhenReady,
    ),
    attachTo: '#gallery-app',
  );
}

CoreThemeMode _loadTheme() {
  try {
    return switch (web.window.localStorage.getItem(_themeKey)) {
      'light' => CoreThemeMode.light,
      'auto' => CoreThemeMode.system,
      _ => CoreThemeMode.dark,
    };
  } catch (_) {
    return CoreThemeMode.dark;
  }
}

void _saveTheme(CoreThemeMode mode) {
  try {
    web.window.localStorage.setItem(
      _themeKey,
      mode == CoreThemeMode.system ? 'auto' : mode.name,
    );
  } catch (_) {
    // Storage can be disabled by the browser or by an embedding page.
  }
}

// CoUI mounts and unmounts modal content through its overlay lifecycle.
void _focusWhenReady(String id) {
  final deadline = DateTime.now().add(const Duration(milliseconds: 500));
  void focus() {
    final element = web.document.getElementById(id);
    if (element != null && element.closest('[inert]') == null) {
      (element as web.HTMLElement).focus(web.FocusOptions(preventScroll: true));
    } else if (DateTime.now().isBefore(deadline)) {
      Timer(const Duration(milliseconds: 16), focus);
    }
  }

  scheduleMicrotask(focus);
}
