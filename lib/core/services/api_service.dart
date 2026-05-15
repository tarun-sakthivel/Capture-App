import 'dart:io';
import 'package:dio/dio.dart';
import 'package:logger/logger.dart';
import '../constants/constants.dart';

class ApiService {
  final Dio _dio = Dio(BaseOptions(
    baseUrl: AppConstants.baseUrl,
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 15),
  ));
  final Logger _logger = Logger();

  ApiService() {
    _dio.interceptors.add(LogInterceptor(
      requestBody: true,
      responseBody: true,
      logPrint: (obj) => _logger.d(obj),
    ));
  }

  String get _prefix => AppConstants.apiPrefix;

  // ─── Model Management ───────────────────────────────────────────

  /// Get the latest model status (round, labels, etc.)
  Future<Map<String, dynamic>> getModelStatus() async {
    try {
      final response = await _dio.get('$_prefix/model/status');
      return Map<String, dynamic>.from(response.data);
    } catch (e) {
      _logger.e('Error fetching model status: $e');
      rethrow;
    }
  }

  /// Download the TFLite model file
  Future<void> downloadModel(String savePath) async {
    try {
      await _dio.download('$_prefix/model/tflite', savePath);
    } catch (e) {
      _logger.e('Error downloading model: $e');
      rethrow;
    }
  }

  // ─── Training & Metrics ─────────────────────────────────────────

  /// Get training summary metrics
  Future<Map<String, dynamic>> getTrainingSummary() async {
    try {
      final response = await _dio.get('$_prefix/metrics/summary');
      return Map<String, dynamic>.from(response.data);
    } catch (e) {
      _logger.e('Error fetching training summary: $e');
      rethrow;
    }
  }

  /// Get privacy budget info
  Future<Map<String, dynamic>> getPrivacyBudget() async {
    try {
      final response = await _dio.get('$_prefix/privacy/budget');
      return Map<String, dynamic>.from(response.data);
    } catch (e) {
      _logger.e('Error fetching privacy budget: $e');
      rethrow;
    }
  }

  /// Get privacy configuration
  Future<Map<String, dynamic>> getPrivacyConfig() async {
    try {
      final response = await _dio.get('$_prefix/privacy/config');
      return Map<String, dynamic>.from(response.data);
    } catch (e) {
      _logger.e('Error fetching privacy config: $e');
      rethrow;
    }
  }

  /// Check if Flower gRPC server is ready
  Future<bool> checkFlowerStatus() async {
    try {
      final response = await _dio.get('$_prefix/model/flower-status');
      return response.data['is_running'] == true;
    } catch (_) {
      return false;
    }
  }

  // ─── Inference & XAI ────────────────────────────────────────────

  /// Send an image for global model classification
  Future<Map<String, dynamic>> classifyImage(File image) async {
    try {
      String fileName = image.path.split('/').last;
      FormData formData = FormData.fromMap({
        "file": await MultipartFile.fromFile(image.path, filename: fileName),
      });

      final response = await _dio.post('$_prefix/model/predict', data: formData);
      return Map<String, dynamic>.from(response.data);
    } catch (e) {
      _logger.e('Error classifying image: $e');
      rethrow;
    }
  }

  /// Get textual explanation (XAI)
  Future<Map<String, dynamic>> getExplanation(File image) async {
    try {
      String fileName = image.path.split('/').last;
      FormData formData = FormData.fromMap({
        "file": await MultipartFile.fromFile(image.path, filename: fileName),
      });

      final response = await _dio.post('$_prefix/xai/explanation', data: formData);
      return Map<String, dynamic>.from(response.data);
    } catch (e) {
      _logger.e('Error getting explanation: $e');
      rethrow;
    }
  }

  /// Get Grad-CAM heatmap overlay (XAI)
  Future<Map<String, dynamic>> getGradCam(File image) async {
    try {
      String fileName = image.path.split('/').last;
      FormData formData = FormData.fromMap({
        "file": await MultipartFile.fromFile(image.path, filename: fileName),
      });

      final response = await _dio.post('$_prefix/xai/gradcam', data: formData);
      return Map<String, dynamic>.from(response.data);
    } catch (e) {
      _logger.e('Error getting Grad-CAM: $e');
      rethrow;
    }
  }

  /// Sync local weights via REST
  Future<Map<String, dynamic>> syncWeights({
    required String clientId,
    required List<List<double>> weights,
    required int sampleCount,
    required double accuracy,
    required int roundId,
  }) async {
    try {
      final response = await _dio.post('$_prefix/model/sync', data: {
        'client_id': clientId,
        'weights': weights,
        'sample_count': sampleCount,
        'accuracy': accuracy,
        'round_id': roundId,
      });
      return Map<String, dynamic>.from(response.data);
    } catch (e) {
      _logger.e('Error syncing weights: $e');
      rethrow;
    }
  }
}
