import 'dart:io';

import 'package:flutter/services.dart';

/// Loads Roboto and Material Icons from the Flutter SDK so widget tests and
/// rendered screenshots use the same text metrics as the real app.
///
/// The test engine defaults to its own square test font ("FlutterTest"), so
/// Roboto is registered under that family name too.
Future<void> loadAppFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) {
    throw StateError('FLUTTER_ROOT is not set; cannot load test fonts.');
  }
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async {
    final file = File('$dir/$name');
    if (!file.existsSync()) {
      throw StateError('Missing font file: ${file.path}');
    }
    return ByteData.sublistView(file.readAsBytesSync());
  }

  // The test engine defaults to its own square test font for styles without a
  // family; register Roboto under those default names as well.
  for (final family in const ['Roboto', 'FlutterTest', 'Ahem', 'sans-serif']) {
    final roboto = FontLoader(family)
      ..addFont(read('roboto-regular.ttf'))
      ..addFont(read('roboto-medium.ttf'))
      ..addFont(read('roboto-bold.ttf'));
    await roboto.load();
  }

  final icons = FontLoader('MaterialIcons')
    ..addFont(read('materialicons-regular.otf'));
  await icons.load();
}
