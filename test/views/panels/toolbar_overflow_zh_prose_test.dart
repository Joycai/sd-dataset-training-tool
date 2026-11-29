import 'package:dataset_training_tool/models/caption_type.dart';
import 'package:material_ui/material_ui.dart';

import 'toolbar_overflow_harness.dart';

void main() {
  sweepToolbarOverflow(locale: const Locale('zh'), format: CaptionFormat.prose);
}
