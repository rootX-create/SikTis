import 'package:flutter/widgets.dart';

import 'core/rootx_store.dart';
import 'rootx_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(RootxApp(store: RootxStore()));
}
