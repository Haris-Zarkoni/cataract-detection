/// Data model untuk response prediksi dari backend.
class PredictionResult {
  final String label;
  final double confidence;
  final double rawOutput;
  final String filename;
  final String status;
  final String? gradcamImage;

  PredictionResult({
    required this.label,
    required this.confidence,
    required this.rawOutput,
    required this.filename,
    required this.status,
    this.gradcamImage,
  });

  /// Parse dari JSON response backend.
  factory PredictionResult.fromJson(Map<String, dynamic> json) {
    return PredictionResult(
      label: json['label'] ?? 'Unknown',
      confidence: (json['confidence'] ?? 0).toDouble(),
      rawOutput: (json['raw_output'] ?? 0).toDouble(),
      filename: json['filename'] ?? '',
      status: json['status'] ?? 'error',
      gradcamImage: json['gradcam_image'] as String?,
    );
  }

  /// Apakah hasilnya katarak?
  bool get isCataract => label == 'Katarak';

  /// Apakah hasilnya normal?
  bool get isNormal => label == 'Normal';

  /// Apakah backend mengembalikan citra Grad-CAM?
  bool get hasGradCam => gradcamImage != null && gradcamImage!.isNotEmpty;
}
