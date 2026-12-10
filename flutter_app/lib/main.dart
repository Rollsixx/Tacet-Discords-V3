import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(TacetDiscordsApp(showStartupBranding: defaultTargetPlatform == TargetPlatform.android));
}
