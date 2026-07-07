import 'dart:io';

import 'package:cradle_aegis_ai/core/providers/websocket_provider.dart';
import 'package:cradle_aegis_ai/services/session_report_document.dart';
import 'package:path_provider/path_provider.dart';

Future<String> exportClinicalSessionReport(List<ClinicalSample> samples) async {
  final bytes = await buildClinicalSessionPdf(samples);
  final directory = await getApplicationDocumentsDirectory();
  final timestamp = DateTime.now()
      .toIso8601String()
      .replaceAll(':', '-')
      .replaceAll('.', '-');
  final file = File('${directory.path}/cradleaegis_session_$timestamp.pdf');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
