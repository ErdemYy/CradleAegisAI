// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter

import 'dart:html' as html;

import 'package:cradle_aegis_ai/core/providers/websocket_provider.dart';
import 'package:cradle_aegis_ai/services/session_report_document.dart';

Future<String> exportClinicalSessionReport(List<ClinicalSample> samples) async {
  final bytes = await buildClinicalSessionPdf(samples);
  final timestamp = DateTime.now()
      .toIso8601String()
      .replaceAll(':', '-')
      .replaceAll('.', '-');
  final fileName = 'cradleaegis_session_$timestamp.pdf';
  final blob = html.Blob([bytes], 'application/pdf');
  final url = html.Url.createObjectUrlFromBlob(blob);
  html.AnchorElement(href: url)
    ..download = fileName
    ..click();
  html.Url.revokeObjectUrl(url);
  return fileName;
}
