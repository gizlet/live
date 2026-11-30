import 'package:flutter/material.dart';

import 'src/app.dart';
import 'src/environment.dart';
import 'src/gizlet_media.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (isGizletDevice()) GizletVideoPlayer.register();
  runApp(const GizletLiveApp());
}
