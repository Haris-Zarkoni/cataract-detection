import 'dart:typed_data';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import '../models/prediction.dart';

/// Service untuk berkomunikasi dengan FastAPI backend.
class ApiService {
  /// URL backend FastAPI.
  /// - Web: http://localhost:8000
  /// - Android emulator: http://10.0.2.2:8000
  /// - Android physical: http://<IP_LAPTOP>:8000 (HP & laptop harus 1 Wi-Fi)
  static String get baseUrl {
    if (kIsWeb) {
      return 'http://localhost:8000';
    }
    return 'http://192.168.18.3:8000';
  }

  /// Kirim gambar ke backend untuk prediksi.
  ///
  /// [imagePath]: Path lokal file gambar (Android).
  /// [imageBytes]: Bytes gambar (Web).
  /// [fileName]: Nama file.
  Future<PredictionResult> predict({
    String? imagePath,
    Uint8List? imageBytes,
    String fileName = 'image.jpg',
  }) async {
    final uri = Uri.parse('$baseUrl/predict');
    final request = http.MultipartRequest('POST', uri);

    if (kIsWeb && imageBytes != null) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          imageBytes,
          filename: fileName,
        ),
      );
    } else if (imagePath != null) {
      final extension = p.extension(imagePath);
      request.files.add(
        await http.MultipartFile.fromPath(
          'file',
          imagePath,
          filename: 'upload$extension',
        ),
      );
    } else {
      throw Exception('Tidak ada gambar untuk dikirim');
    }

    final streamedResponse = await request.send().timeout(
          const Duration(seconds: 40),
          onTimeout: () {
            throw Exception(
              'Koneksi timeout. Pastikan backend berjalan.',
            );
          },
        );

    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      final Map<String, dynamic> json =
          jsonDecode(response.body) as Map<String, dynamic>;
      return PredictionResult.fromJson(json);
    } else {
      String detail = 'Gagal prediksi (HTTP ${response.statusCode})';
      try {
        final Map<String, dynamic> err =
            jsonDecode(response.body) as Map<String, dynamic>;
        if (err['detail'] != null) {
          detail = err['detail'].toString();
        }
      } catch (_) {}
      throw Exception(detail);
    }
  }

  /// Cek koneksi ke backend.
  Future<bool> checkConnection() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/'))
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
