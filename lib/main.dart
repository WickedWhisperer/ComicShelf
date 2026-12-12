import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/comic_shelf_app.dart';

void main() {
  runApp(const ProviderScope(child: ComicShelfApp()));
}
