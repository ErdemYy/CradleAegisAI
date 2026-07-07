import 'package:cradle_aegis_ai/core/providers/websocket_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class ClinicalSessionSummary {
  const ClinicalSessionSummary({
    required this.meanCdi,
    required this.peakCdi,
    required this.duration,
    required this.sampleCount,
    required this.meanBpm,
    required this.peakBpm,
    required this.eventCount,
  });

  final double meanCdi;
  final int peakCdi;
  final Duration duration;
  final int sampleCount;
  final double meanBpm;
  final int peakBpm;
  final int eventCount;
}

ClinicalSessionSummary summarizeClinicalSession(List<ClinicalSample> samples) {
  if (samples.isEmpty) {
    return const ClinicalSessionSummary(
      meanCdi: 0,
      peakCdi: 0,
      duration: Duration.zero,
      sampleCount: 0,
      meanBpm: 0,
      peakBpm: 0,
      eventCount: 0,
    );
  }

  final peak = samples.fold<int>(0, (current, sample) {
    return sample.score > current ? sample.score : current;
  });
  final total = samples.fold<int>(0, (sum, sample) => sum + sample.score);
  final bpmSamples = samples.where((sample) => sample.bpm > 0).toList();
  final bpmTotal = bpmSamples.fold<int>(0, (sum, sample) => sum + sample.bpm);
  final peakBpm = bpmSamples.fold<int>(0, (current, sample) {
    return sample.bpm > current ? sample.bpm : current;
  });
  final eventCount = samples.where((sample) => sample.event != null).length;
  final duration = samples.last.timestamp.difference(samples.first.timestamp);

  return ClinicalSessionSummary(
    meanCdi: total / samples.length,
    peakCdi: peak,
    duration: duration,
    sampleCount: samples.length,
    meanBpm: bpmSamples.isEmpty ? 0 : bpmTotal / bpmSamples.length,
    peakBpm: peakBpm,
    eventCount: eventCount,
  );
}

Future<List<int>> buildClinicalSessionPdf(List<ClinicalSample> samples) async {
  final summary = summarizeClinicalSession(samples);
  final generatedAt = DateTime.now().toIso8601String();
  final document = pw.Document();

  document.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      build: (context) {
        return pw.Container(
          padding: const pw.EdgeInsets.all(28),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'CradleAegis AI Clinical Session',
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Text('Generated: $generatedAt'),
              pw.SizedBox(height: 28),
              _metricRow('Mean CDI', summary.meanCdi.toStringAsFixed(1)),
              _metricRow('Peak CDI', summary.peakCdi.toString()),
              _metricRow('Mean BPM', summary.meanBpm.toStringAsFixed(1)),
              _metricRow('Peak BPM', summary.peakBpm.toString()),
              _metricRow('Smart Events', summary.eventCount.toString()),
              _metricRow('Duration', _formatDuration(summary.duration)),
              _metricRow('Samples', summary.sampleCount.toString()),
              pw.SizedBox(height: 24),
              pw.Text(
                'RAM-only telemetry export. No raw image or video frames are stored in this report.',
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.grey700,
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  return document.save();
}

pw.Widget _metricRow(String label, String value) {
  return pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 12),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        pw.Text(value),
      ],
    ),
  );
}

String _formatDuration(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds.remainder(60);
  return '${minutes}m ${seconds}s';
}
