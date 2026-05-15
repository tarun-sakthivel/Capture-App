import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'api_service.dart';
import '../constants/constants.dart';

class ModelManager {
  final ApiService _apiService;
  late Box _box;

  ModelManager(this._apiService);

  Future<void> init() async {
    _box = await Hive.openBox(AppConstants.modelBoxName);
  }

  // ─── Version ───────────────────────────────────────────────────

  /// The round number stored as a string, e.g. "0", "1", ...
  String get currentLocalVersion =>
      _box.get(AppConstants.modelVersionKey, defaultValue: '-1');

  String? get localModelPath => _box.get(AppConstants.localModelPathKey);

  Future<bool> checkForUpdates() async {
    try {
      final data = await _apiService.getModelStatus();
      final remoteVersion = data['current_round']?.toString() ?? '0';
      return remoteVersion != currentLocalVersion;
    } catch (_) {
      return false;
    }
  }

  Future<String> updateModel() async {
    final data = await _apiService.getModelStatus();
    final remoteVersion = data['current_round']?.toString() ?? '0';

    final directory = await getApplicationDocumentsDirectory();
    final filePath = p.join(directory.path, 'model_v$remoteVersion.tflite');

    await _apiService.downloadModel(filePath);

    await _box.put(AppConstants.modelVersionKey, remoteVersion);
    await _box.put(AppConstants.localModelPathKey, filePath);

    return filePath;
  }

  // ─── Metrics ───────────────────────────────────────────────────

  /// Fetches the training summary and returns a flat map
  /// aligned with what the dashboard grid shows.
  Future<Map<String, dynamic>> fetchMetrics() async {
    try {
      final summary = await _apiService.getTrainingSummary();

      final Map<String, dynamic> result = {
        'accuracy': (summary['latest_accuracy'] ?? 0.0).toDouble(),
        'f1_score': (summary['latest_f1'] ?? 0.0).toDouble(),
        'auc_roc': (summary['latest_auc_roc'] ?? 0.0).toDouble(),
        'round_id': summary['total_rounds'] ?? 0,
        'total_rounds': summary['total_rounds'] ?? 0,
        'avg_latency': summary['avg_latency'] ?? 0.0,
        'total_comm': summary['total_comm'] ?? 0.0,
      };

      await _box.put(AppConstants.metricsKey, result);
      return result;
    } catch (e) {
      final cached = _box.get(AppConstants.metricsKey);
      if (cached is Map) return Map<String, dynamic>.from(cached);
      return {};
    }
  }

  Map<String, dynamic>? get cachedMetrics {
    final m = _box.get(AppConstants.metricsKey);
    if (m is Map) return Map<String, dynamic>.from(m);
    return null;
  }

  // ─── Privacy Info ───────────────────────────────────────────────

  /// Fetches privacy budget + config and merges them into one map.
  Future<Map<String, dynamic>> fetchPrivacyInfo() async {
    try {
      final budget = await _apiService.getPrivacyBudget();
      final config = await _apiService.getPrivacyConfig();
      final merged = {
        ...budget, // epsilon_spent, delta, max_epsilon
        ...config, // clipping_threshold, noise_multiplier
      };
      await _box.put(AppConstants.privacyKey, merged);
      return merged;
    } catch (_) {
      final cached = _box.get(AppConstants.privacyKey);
      if (cached is Map) return Map<String, dynamic>.from(cached);
      return {};
    }
  }

  Map<String, dynamic>? get cachedPrivacyInfo {
    final p = _box.get(AppConstants.privacyKey);
    if (p is Map) return Map<String, dynamic>.from(p);
    return null;
  }

  // ─── Current round (for sync) ────────────────────────────────────

  /// Returns the current model round number (int).
  Future<int> getCurrentRound() async {
    try {
      final data = await _apiService.getModelStatus();
      return (data['current_round'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }
}
