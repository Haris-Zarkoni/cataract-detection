import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:percent_indicator/percent_indicator.dart';
import '../models/prediction.dart';
import '../theme/app_theme.dart';

/// Halaman hasil prediksi.
class ResultScreen extends StatelessWidget {
  final PredictionResult result;
  final Uint8List? imageBytes;

  const ResultScreen({
    super.key,
    required this.result,
    this.imageBytes,
  });

  @override
  Widget build(BuildContext context) {
    final isCataract = result.isCataract;
    final color = isCataract ? AppColors.katarak : AppColors.normal;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Hasil Deteksi'),
        leading: IconButton(
          icon: const Icon(Icons.home_outlined),
          onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildResultCard(isCataract, color),
              const SizedBox(height: 16),
              result.hasGradCam ? _buildGradCamCard() : _buildImageCard(),
              const SizedBox(height: 16),
              _buildDetailCard(),
              const SizedBox(height: 16),
              _buildDisclaimer(),
              const SizedBox(height: 20),
              _buildActions(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResultCard(bool isCataract, Color color) {
    final icon = isCataract
        ? Icons.warning_amber_rounded
        : Icons.check_circle_rounded;
    final title = isCataract ? 'Katarak Terdeteksi' : 'Mata Normal';
    final subtitle = isCataract
        ? 'Segera konsultasikan dengan dokter spesialis mata.'
        : 'Kondisi mata terlihat normal. Tetap jaga kesehatan mata.';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withOpacity(0.12), Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.4),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 40),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          // Radial gauge probabilitas
          CircularPercentIndicator(
            radius: 72,
            lineWidth: 12,
            percent: (result.confidence / 100).clamp(0.0, 1.0),
            animation: true,
            animationDuration: 1200,
            curve: Curves.easeOutCubic,
            progressColor: color,
            backgroundColor: color.withOpacity(0.15),
            circularStrokeCap: CircularStrokeCap.round,
            center: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${result.confidence.toStringAsFixed(1)}%',
                  style: GoogleFonts.poppins(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  'Tingkat Probabilitas',
                  style: GoogleFonts.poppins(
                    fontSize: 9,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.06);
  }

  Widget _buildImageCard() {
    final bytes = imageBytes;
    if (bytes == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: AspectRatio(
          aspectRatio: 1.4,
          child: Image.memory(bytes, fit: BoxFit.cover),
        ),
      ),
    ).animate().fadeIn(delay: 150.ms, duration: 500.ms);
  }

  Widget _buildGradCamCard() {
    final bytes = imageBytes;
    final gradcam = result.gradcamImage;
    if (bytes == null || !result.hasGradCam) return const SizedBox.shrink();

    return _GradCamSlider(
      originalBytes: bytes,
      gradcamBase64: gradcam!,
    );
  }

  Widget _buildDetailCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.06),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Detail Hasil',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          _detailRow('Klasifikasi', result.label),
          _detailRow('Confidence', '${result.confidence.toStringAsFixed(2)}%'),
          _detailRow('Raw Output (Sigmoid)', result.rawOutput.toStringAsFixed(4)),
          _detailRow('Model', 'MobileNetV2 + CLAHE'),
          _detailRow('File', result.filename),
        ],
      ),
    ).animate().fadeIn(delay: 250.ms, duration: 500.ms);
  }

  Widget _detailRow(String key, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            key,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDisclaimer() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline,
            size: 20,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Hasil prediksi ini berbasis AI dan hanya digunakan sebagai sistem pendukung keputusan. Silakan konsultasikan dengan dokter spesialis mata untuk diagnosis medis lebih lanjut.',
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 350.ms, duration: 500.ms);
  }

  Widget _buildActions(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () =>
                Navigator.of(context).popUntil((r) => r.isFirst),
            icon: const Icon(Icons.refresh_outlined, size: 20),
            label: const Text('Analisis Citra Lain'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Hasil disimpan ke riwayat.'),
                  backgroundColor: AppColors.primaryDark,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            icon: const Icon(Icons.bookmark_add_outlined, size: 20),
            label: const Text('Simpan Riwayat'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
            ),
          ),
        ),
      ],
    ).animate().fadeIn(delay: 450.ms, duration: 500.ms);
  }
}

/// Kartu visualisasi Grad-CAM dengan slider perbandingan
/// "Citra Asli" <-> "Citra Asli + Heatmap".
class _GradCamSlider extends StatefulWidget {
  final Uint8List originalBytes;
  final String gradcamBase64;

  const _GradCamSlider({
    required this.originalBytes,
    required this.gradcamBase64,
  });

  @override
  State<_GradCamSlider> createState() => _GradCamSliderState();
}

class _GradCamSliderState extends State<_GradCamSlider> {
  double _heatmapOpacity = 1.0;

  @override
  Widget build(BuildContext context) {
    final Uint8List gradcamBytes;
    try {
      gradcamBytes = base64Decode(widget.gradcamBase64);
    } catch (_) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.06),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.grid_on_outlined,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Visualisasi Grad-CAM',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Geser untuk melihat area fokus model',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: 1.4,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(widget.originalBytes, fit: BoxFit.cover),
                  Opacity(
                    opacity: _heatmapOpacity,
                    child: Image.memory(gradcamBytes, fit: BoxFit.cover),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Slider(
            value: _heatmapOpacity,
            min: 0,
            max: 1,
            divisions: 20,
            activeColor: AppColors.primary,
            inactiveColor: AppColors.primary.withOpacity(0.2),
            label: '${(_heatmapOpacity * 100).round()}%',
            onChanged: (value) => setState(() => _heatmapOpacity = value),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _sliderLabel('Citra Asli', _heatmapOpacity < 0.1),
              _sliderLabel('Citra Asli + Heatmap', _heatmapOpacity > 0.9),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(delay: 200.ms, duration: 500.ms);
  }

  Widget _sliderLabel(String text, bool active) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: active
            ? AppColors.primary.withOpacity(0.1)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: active ? FontWeight.w600 : FontWeight.w400,
          color: active ? AppColors.primary : AppColors.textSecondary,
        ),
      ),
    );
  }
}
