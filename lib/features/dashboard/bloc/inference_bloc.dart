import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/services/tflite_service.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/model_manager.dart';
import '../../../core/services/flower_service.dart';
import '../../../core/services/audit_service.dart';
import '../../../core/constants/constants.dart';

// ─── Events ──────────────────────────────────────────────────────────────────
abstract class InferenceEvent {}

class LoadInferenceModel extends InferenceEvent {
  final String path;
  LoadInferenceModel(this.path);
}

class PickImage extends InferenceEvent {
  final ImageSource source;
  PickImage(this.source);
}

class RunInference extends InferenceEvent {}

/// Calls server /model/predict for real-time global model inference.
class RunGlobalInference extends InferenceEvent {}

/// Calls XAI /explanation endpoint to get a text explanation from the server.
class TestGlobalExplanation extends InferenceEvent {}

/// Calls XAI /gradcam endpoint to get a heatmap overlay from the server.
class GetGradCamHeatmap extends InferenceEvent {}

class TrainOnImage extends InferenceEvent {
  final String label;
  TrainOnImage(this.label);
}

class StartFlowerSync extends InferenceEvent {}

// ─── States ──────────────────────────────────────────────────────────────────
abstract class InferenceState {}

class InferenceInitial extends InferenceState {}
class InferenceModelLoading extends InferenceState {}
class InferenceModelReady extends InferenceState {}

class InferenceImageSelected extends InferenceState {
  final File image;
  InferenceImageSelected(this.image);
}

class InferenceRunning extends InferenceState {
  final File image;
  InferenceRunning(this.image);
}

class GlobalExplanationRunning extends InferenceState {
  final File image;
  GlobalExplanationRunning(this.image);
}

class GlobalInferenceRunning extends InferenceState {
  final File image;
  GlobalInferenceRunning(this.image);
}

class GlobalGradCamRunning extends InferenceState {
  final File image;
  GlobalGradCamRunning(this.image);
}

class InferenceResult extends InferenceState {
  final File image;
  final String prediction;

  /// Prediction from the global model (/model/predict)
  final String? globalPrediction;
  final double? globalConfidence;

  /// Textual explanation returned by /xai/explanation
  final String? globalExplanation;

  /// List of important features returned by /xai/explanation
  final List<String>? globalFeatures;

  /// Base64 encoded heatmap overlay from /xai/gradcam
  final String? heatmapBase64;

  /// Metadata from the global model
  final String? modelType;
  final Map<String, double>? probabilities;

  final bool synced;

  InferenceResult(
    this.image,
    this.prediction, {
    this.globalPrediction,
    this.globalConfidence,
    this.globalExplanation,
    this.globalFeatures,
    this.heatmapBase64,
    this.modelType,
    this.probabilities,
    this.synced = false,
  });
}

class InferenceError extends InferenceState {
  final String message;
  final File? image;
  InferenceError(this.message, {this.image});
}

class TrainingInProgress extends InferenceState {
  final File image;
  TrainingInProgress(this.image);
}

class TrainingSuccess extends InferenceState {
  final String message;
  final String syncStatus; // "accepted" or "accepted_offline"
  final File image;
  TrainingSuccess(this.message, this.syncStatus, this.image);
}

class FlowerSyncInProgress extends InferenceState {}

class FlowerSyncSuccess extends InferenceState {
  final String message;
  FlowerSyncSuccess(this.message);
}

class FlowerSyncError extends InferenceState {
  final String message;
  FlowerSyncError(this.message);
}

// ─── Bloc ─────────────────────────────────────────────────────────────────────
class InferenceBloc extends Bloc<InferenceEvent, InferenceState> {
  final TFLiteService tfliteService;
  final ApiService apiService;
  final FlowerService flowerService;
  final ModelManager modelManager;
  final AuditService auditService;
  final ImagePicker _picker = ImagePicker();

  File? _selectedImage;
  String? _lastLocalPrediction;
  String? _lastGlobalPrediction;
  double? _lastGlobalConfidence;
  String? _lastGlobalExplanation;
  List<String>? _lastGlobalFeatures;
  String? _lastHeatmapBase64;
  String? _lastModelType;
  Map<String, double>? _lastProbabilities;

  InferenceBloc(
    this.tfliteService,
    this.apiService,
    this.flowerService,
    this.modelManager,
    this.auditService,
  ) : super(InferenceInitial()) {
    // ── Load model ────────────────────────────────────────────────
    on<LoadInferenceModel>((event, emit) async {
      emit(InferenceModelLoading());
      try {
        await tfliteService.loadModel(event.path);
        await auditService.log('Load Model', 'Success', details: 'Path: ${event.path}');
        emit(InferenceModelReady());
      } catch (e) {
        await auditService.log('Load Model', 'Failed', details: e.toString());
        emit(InferenceError('Failed to load model: $e', image: _selectedImage));
      }
    });

    // ── Pick image ────────────────────────────────────────────────
    on<PickImage>((event, emit) async {
      try {
        final picked = await _picker.pickImage(source: event.source);
        if (picked != null) {
          _selectedImage = File(picked.path);
          _lastLocalPrediction = null;
          _lastGlobalPrediction = null;
          _lastGlobalConfidence = null;
          _lastGlobalExplanation = null;
          _lastGlobalFeatures = null;
          _lastHeatmapBase64 = null;
          _lastModelType = null;
          _lastProbabilities = null;
          await auditService.log('Pick Image', 'Success', details: 'Source: ${event.source}');
          emit(InferenceImageSelected(_selectedImage!));
        }
      } catch (e) {
        await auditService.log('Pick Image', 'Failed', details: e.toString());
        emit(InferenceError('Failed to pick image: $e', image: _selectedImage));
      }
    });

    // ── Run local TFLite inference ────────────────────────────────
    on<RunInference>((event, emit) async {
      if (_selectedImage == null) {
        emit(InferenceError('No image selected'));
        return;
      }
      if (!tfliteService.isModelLoaded) {
        emit(InferenceError('Model not loaded. Please download it first.'));
        return;
      }
      emit(InferenceRunning(_selectedImage!));
      try {
        final prediction = await tfliteService.predictEmotion(_selectedImage!);
        _lastLocalPrediction = prediction;
        await auditService.log('Local Inference', 'Success', details: 'Prediction: $prediction');
        emit(InferenceResult(
          _selectedImage!,
          prediction,
          globalPrediction: _lastGlobalPrediction,
          globalConfidence: _lastGlobalConfidence,
          globalExplanation: _lastGlobalExplanation,
          globalFeatures: _lastGlobalFeatures,
          heatmapBase64: _lastHeatmapBase64,
          modelType: _lastModelType,
          probabilities: _lastProbabilities,
          synced: false,
        ));
      } catch (e) {
        await auditService.log('Local Inference', 'Failed', details: e.toString());
        emit(InferenceError('Inference failed: $e', image: _selectedImage));
      }
    });

    // ── Run global server prediction ─────────────────────────────
    on<RunGlobalInference>((event, emit) async {
      if (_selectedImage == null) {
        emit(InferenceError('No image selected'));
        return;
      }
      emit(GlobalInferenceRunning(_selectedImage!));
      try {
        final result = await apiService.classifyImage(_selectedImage!);
        _lastGlobalPrediction = result['label']?.toString() ?? 'Unknown';
        _lastGlobalConfidence = (result['confidence'] as num?)?.toDouble();
        _lastModelType = result['model_type']?.toString();
        
        if (result['probabilities'] is Map) {
          _lastProbabilities = (result['probabilities'] as Map).map(
            (k, v) => MapEntry(k.toString(), (v as num).toDouble()),
          );
        }

        await auditService.log('Global Prediction', 'Success', 
            details: 'Label: $_lastGlobalPrediction, Conf: $_lastGlobalConfidence, Model: $_lastModelType');
        
        emit(InferenceResult(
          _selectedImage!,
          _lastLocalPrediction ?? 'Unknown',
          globalPrediction: _lastGlobalPrediction,
          globalConfidence: _lastGlobalConfidence,
          globalExplanation: _lastGlobalExplanation,
          globalFeatures: _lastGlobalFeatures,
          heatmapBase64: _lastHeatmapBase64,
          modelType: _lastModelType,
          probabilities: _lastProbabilities,
          synced: false,
        ));
      } catch (e) {
        await auditService.log('Global Prediction', 'Failed', details: e.toString());
        emit(InferenceError('Global prediction failed: $e', image: _selectedImage));
      }
    });

    // ── Get server-side XAI explanation ──────────────────────────
    on<TestGlobalExplanation>((event, emit) async {
      if (_selectedImage == null) {
        emit(InferenceError('No image selected'));
        return;
      }
      emit(GlobalExplanationRunning(_selectedImage!));
      try {
        final result = await apiService.getExplanation(_selectedImage!);
        _lastGlobalExplanation = result['explanation']?.toString() ?? 'No explanation';
        _lastGlobalFeatures = result['features'] is List
            ? List<String>.from(result['features'])
            : <String>[];

        await auditService.log('Get XAI Explanation', 'Success');
        emit(InferenceResult(
          _selectedImage!,
          _lastLocalPrediction ?? 'Unknown',
          globalPrediction: _lastGlobalPrediction,
          globalConfidence: _lastGlobalConfidence,
          globalExplanation: _lastGlobalExplanation,
          globalFeatures: _lastGlobalFeatures,
          heatmapBase64: _lastHeatmapBase64,
          modelType: _lastModelType,
          probabilities: _lastProbabilities,
          synced: false,
        ));
      } catch (e) {
        await auditService.log('Get XAI Explanation', 'Failed', details: e.toString());
        emit(InferenceError('Explanation failed: $e', image: _selectedImage));
      }
    });

    // ── Get server-side Grad-CAM heatmap ─────────────────────────
    on<GetGradCamHeatmap>((event, emit) async {
      if (_selectedImage == null) {
        emit(InferenceError('No image selected'));
        return;
      }
      emit(GlobalGradCamRunning(_selectedImage!));
      try {
        final result = await apiService.getGradCam(_selectedImage!);
        _lastHeatmapBase64 = result['heatmap_overlay']?.toString();

        await auditService.log('Get Grad-CAM', 'Success');
        emit(InferenceResult(
          _selectedImage!,
          _lastLocalPrediction ?? 'Unknown',
          globalPrediction: _lastGlobalPrediction,
          globalConfidence: _lastGlobalConfidence,
          globalExplanation: _lastGlobalExplanation,
          globalFeatures: _lastGlobalFeatures,
          heatmapBase64: _lastHeatmapBase64,
          modelType: _lastModelType,
          probabilities: _lastProbabilities,
          synced: false,
        ));
      } catch (e) {
        await auditService.log('Get Grad-CAM', 'Failed', details: e.toString());
        emit(InferenceError('Grad-CAM failed: $e', image: _selectedImage));
      }
    });

    // ── Train & sync weights ──────────────────────────────────────
    on<TrainOnImage>((event, emit) async {
      if (_selectedImage == null) {
        emit(InferenceError('No image selected to train'));
        return;
      }
      emit(TrainingInProgress(_selectedImage!));
      try {
        // Simulate local training on device
        await Future.delayed(const Duration(seconds: 2));

        final currentRound = await modelManager.getCurrentRound();
        final numClasses = AppConstants.labels.length;
        final List<List<double>> weightMatrix = List.generate(
          128,
          (i) => List.generate(numClasses, (j) => 0.01 * (i + j)),
        );
        final List<double> biases = List.generate(numClasses, (i) => 0.05 * i);
        final List<List<double>> simulatedWeights = [...weightMatrix, biases];

        final resp = await apiService.syncWeights(
          clientId: 'client_${DateTime.now().millisecondsSinceEpoch}',
          weights: simulatedWeights,
          sampleCount: 1,
          accuracy: 0.95,
          roundId: currentRound,
        );

        final syncStatus = resp['status']?.toString() ?? 'accepted';
        final syncMsg = resp['message']?.toString() ?? 'Weights synced.';

        await auditService.log('Sync Weights', 'Success', details: 'Round: $currentRound, Status: $syncStatus');
        emit(TrainingSuccess(
          'Label "${event.label}" synced. $syncMsg',
          syncStatus,
          _selectedImage!,
        ));
      } catch (e) {
        await auditService.log('Sync Weights', 'Failed', details: e.toString());
        emit(InferenceError('Training sync failed: $e', image: _selectedImage));
      }
    });

    // ── Flower gRPC Sync ──────────────────────────────────────────
    on<StartFlowerSync>((event, emit) async {
      emit(FlowerSyncInProgress());
      try {
        final success = await flowerService.connectAndSync();
        if (success) {
          await auditService.log('Flower gRPC Sync', 'Success');
          emit(FlowerSyncSuccess('Federated Learning sync completed via gRPC!'));
        } else {
          await auditService.log('Flower gRPC Sync', 'Failed', details: 'Server not ready or connection error');
          emit(FlowerSyncError('Flower server is not ready or connection failed. Check REST status first.'));
        }
      } catch (e) {
        await auditService.log('Flower gRPC Sync', 'Error', details: e.toString());
        emit(FlowerSyncError('Flower gRPC Sync Error: $e'));
      }
    });
  }
}
