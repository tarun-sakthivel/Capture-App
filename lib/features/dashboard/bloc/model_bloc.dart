import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/services/model_manager.dart';
import '../../../core/services/audit_service.dart';

// ─── Events ──────────────────────────────────────────────────────────────────
abstract class ModelEvent {}

class InitializeModel extends ModelEvent {}
class CheckForUpdate extends ModelEvent {}
class UpdateModel extends ModelEvent {}
class RefreshMetrics extends ModelEvent {}

// ─── States ──────────────────────────────────────────────────────────────────
abstract class ModelState {}

class ModelInitial extends ModelState {}
class ModelLoading extends ModelState {}

class ModelLoaded extends ModelState {
  final String localVersion;
  final String? localPath;
  final Map<String, dynamic>? metrics;
  final Map<String, dynamic>? privacyInfo;
  final bool hasUpdate;

  ModelLoaded({
    required this.localVersion,
    this.localPath,
    this.metrics,
    this.privacyInfo,
    this.hasUpdate = false,
  });
}

class ModelError extends ModelState {
  final String message;
  ModelError(this.message);
}

// ─── Bloc ─────────────────────────────────────────────────────────────────────
class ModelBloc extends Bloc<ModelEvent, ModelState> {
  final ModelManager modelManager;
  final AuditService auditService;

  ModelBloc(this.modelManager, this.auditService) : super(ModelInitial()) {
    on<InitializeModel>((event, emit) async {
      emit(ModelLoading());
      try {
        await modelManager.init();
        await auditService.log('Init Local DB', 'Success');

        // Auto-download model if we don't have one locally
        if (modelManager.localModelPath == null) {
          try {
            await modelManager.updateModel();
            await auditService.log('Initial Model Download', 'Success');
          } catch (e) {
            await auditService.log('Initial Model Download', 'Failed', details: e.toString());
          }
        }

        final hasUpdate = await modelManager.checkForUpdates();
        final metrics = await modelManager.fetchMetrics();
        final privacyInfo = await modelManager.fetchPrivacyInfo();

        emit(ModelLoaded(
          localVersion: modelManager.currentLocalVersion,
          localPath: modelManager.localModelPath,
          metrics: metrics,
          privacyInfo: privacyInfo,
          hasUpdate: hasUpdate,
        ));
      } catch (e) {
        emit(ModelError(e.toString()));
      }
    });

    on<CheckForUpdate>((event, emit) async {
      if (state is ModelLoaded) {
        final current = state as ModelLoaded;
        try {
          final hasUpdate = await modelManager.checkForUpdates();
          await auditService.log('Check for Updates', 'Success', details: 'Update available: $hasUpdate');
          emit(ModelLoaded(
            localVersion: current.localVersion,
            localPath: current.localPath,
            metrics: current.metrics,
            privacyInfo: current.privacyInfo,
            hasUpdate: hasUpdate,
          ));
        } catch (e) {
          await auditService.log('Check for Updates', 'Failed', details: e.toString());
          emit(ModelError(e.toString()));
        }
      }
    });

    on<UpdateModel>((event, emit) async {
      emit(ModelLoading());
      try {
        final newPath = await modelManager.updateModel();
        final metrics = await modelManager.fetchMetrics();
        final privacyInfo = await modelManager.fetchPrivacyInfo();
        await auditService.log('Update Model', 'Success', details: 'Path: $newPath');
        emit(ModelLoaded(
          localVersion: modelManager.currentLocalVersion,
          localPath: newPath,
          metrics: metrics,
          privacyInfo: privacyInfo,
          hasUpdate: false,
        ));
      } catch (e) {
        await auditService.log('Update Model', 'Failed', details: e.toString());
        emit(ModelError(e.toString()));
      }
    });

    on<RefreshMetrics>((event, emit) async {
      if (state is ModelLoaded) {
        final current = state as ModelLoaded;
        try {
          final metrics = await modelManager.fetchMetrics();
          final privacyInfo = await modelManager.fetchPrivacyInfo();
          await auditService.log('Refresh Metrics', 'Success');
          emit(ModelLoaded(
            localVersion: current.localVersion,
            localPath: current.localPath,
            metrics: metrics,
            privacyInfo: privacyInfo,
            hasUpdate: current.hasUpdate,
          ));
        } catch (e) {
          await auditService.log('Refresh Metrics', 'Failed', details: e.toString());
        }
      }
    });
  }
}
