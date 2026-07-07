import 'package:cradle_aegis_ai/core/providers/websocket_provider.dart';
import 'session_report_exporter_stub.dart'
    if (dart.library.io) 'session_report_exporter_io.dart'
    if (dart.library.html) 'session_report_exporter_web.dart'
    as platform;

Future<String> exportClinicalSessionReport(List<ClinicalSample> samples) {
  return platform.exportClinicalSessionReport(samples);
}
