import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../bloc/model_bloc.dart';
import '../bloc/inference_bloc.dart';
import '../widgets/metrics_card.dart';
import '../../../core/constants/constants.dart';
import '../../../core/services/audit_service.dart';

// ignore_for_file: deprecated_member_use

enum AppMode { inference, train }

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  AppMode _currentMode = AppMode.inference;
  String? _selectedTrainingLabel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      appBar: AppBar(
        title: const Text(
          'Emotion AI Dashboard',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.blueAccent),
            onPressed: () {
              context.read<ModelBloc>().add(CheckForUpdate());
              context.read<ModelBloc>().add(RefreshMetrics());
            },
          ),
        ],
      ),
      body: BlocListener<ModelBloc, ModelState>(
        listener: (context, state) {
          if (state is ModelLoaded && state.localPath != null) {
            context.read<InferenceBloc>().add(
                  LoadInferenceModel(state.localPath!),
                );
          }
          if (state is ModelError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.redAccent,
              ),
            );
          }
        },
        child: BlocListener<InferenceBloc, InferenceState>(
          listener: (context, state) {
            if (state is TrainingSuccess) {
              final isOffline = state.syncStatus == 'accepted_offline';
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: isOffline ? Colors.orange : Colors.green,
                ),
              );
              context.read<ModelBloc>().add(RefreshMetrics());
            }
            if (state is InferenceError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: Colors.redAccent,
                ),
              );
            }
            if (state is FlowerSyncSuccess) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: Colors.indigo,
                ),
              );
              context.read<ModelBloc>().add(RefreshMetrics());
            }
            if (state is FlowerSyncError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: Colors.redAccent,
                ),
              );
            }
          },
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildModelStatusSection(context),
                const SizedBox(height: 24),
                _buildModeSelector(),
                const SizedBox(height: 24),
                if (_currentMode == AppMode.inference) ...[
                  const Text(
                    'Real-time Inference',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildInferenceSection(context),
                ] else ...[
                  const Text(
                    'Local Training & Sync',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildTrainingSection(context),
                ],
                const SizedBox(height: 24),
                const Text(
                  'System Metrics',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 16),
                _buildMetricsGrid(context),
                const SizedBox(height: 24),
                const Text(
                  'Interaction Logs (Audit)',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 16),
                _buildAuditLogs(context),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModeSelector() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeButton(
              title: 'Inference',
              icon: Icons.auto_awesome,
              isSelected: _currentMode == AppMode.inference,
              onTap: () => setState(() => _currentMode = AppMode.inference),
            ),
          ),
          Expanded(
            child: _ModeButton(
              title: 'Train Data',
              icon: Icons.model_training,
              isSelected: _currentMode == AppMode.train,
              onTap: () => setState(() => _currentMode = AppMode.train),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrainingSection(BuildContext context) {
    return BlocBuilder<InferenceBloc, InferenceState>(
      builder: (context, state) {
        bool isTraining = state is TrainingInProgress;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 15,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              if (state is InferenceImageSelected ||
                  state is InferenceRunning ||
                  state is InferenceResult ||
                  state is TrainingInProgress ||
                  state is TrainingSuccess ||
                  state is InferenceError) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    alignment: Alignment.topRight,
                    children: [
                      if ((state as dynamic).image != null)
                        Image.file(
                          (state as dynamic).image,
                          height: 200,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        )
                      else
                        Container(
                          height: 200,
                          width: double.infinity,
                          color: Colors.grey[200],
                          child: const Icon(Icons.image_not_supported, size: 50, color: Colors.grey),
                        ),
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: CircleAvatar(
                          backgroundColor: Colors.black54,
                          child: IconButton(
                            icon: const Icon(Icons.refresh, color: Colors.white),
                            onPressed: () => context.read<InferenceBloc>().add(
                                  PickImage(ImageSource.camera),
                                ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Select Ground Truth Label',
                  style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: AppConstants.labels.map((label) {
                    bool isSelected = _selectedTrainingLabel == label;
                    return ChoiceChip(
                      label: Text(label),
                      selected: isSelected,
                      onSelected: (selected) {
                        setState(() {
                          _selectedTrainingLabel = selected ? label : null;
                        });
                      },
                      selectedColor: Colors.blueAccent.withOpacity(0.2),
                      checkmarkColor: Colors.blueAccent,
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
                if (isTraining)
                  const Column(
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 8),
                      Text('Syncing Weights...', style: TextStyle(fontSize: 12)),
                    ],
                  )
                else if (state is InferenceError)
                  Column(
                    children: [
                      const Icon(Icons.error_outline, color: Colors.redAccent),
                      const SizedBox(height: 8),
                      Text(
                        'Error: ${state.message}',
                        style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => context.read<InferenceBloc>().add(PickImage(ImageSource.camera)),
                        child: const Text('Try Again'),
                      ),
                    ],
                  )
                else
                  ElevatedButton.icon(
                    onPressed: _selectedTrainingLabel != null
                        ? () => context.read<InferenceBloc>().add(
                              TrainOnImage(_selectedTrainingLabel!),
                            )
                        : null,
                    icon: const Icon(Icons.cloud_upload),
                    label: const Text('Manual REST Sync'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blueAccent,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      disabledBackgroundColor: Colors.grey[300],
                    ),
                  ),
                const Text(
                  'Simulates local training and sends weights via REST API',
                  style: TextStyle(fontSize: 10, color: Colors.grey),
                ),
                const SizedBox(height: 12),
                const Divider(),
                const SizedBox(height: 12),
                if (state is FlowerSyncInProgress)
                  const Column(
                    children: [
                      CircularProgressIndicator(color: Colors.indigo),
                      SizedBox(height: 8),
                      Text('Flower gRPC Handshake...', style: TextStyle(fontSize: 12, color: Colors.indigo)),
                    ],
                  )
                else
                  ElevatedButton.icon(
                    onPressed: () => context.read<InferenceBloc>().add(StartFlowerSync()),
                    icon: const Icon(Icons.hub),
                    label: const Text('Flower Federated Sync'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                const Text(
                  'Uses Flower gRPC protocol for official federated aggregation',
                  style: TextStyle(fontSize: 10, color: Colors.grey),
                ),
              ] else
                _buildCapturePlaceholder(context),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCapturePlaceholder(BuildContext context) {
    return Column(
      children: [
        const Icon(Icons.add_a_photo_outlined, size: 64, color: Colors.grey),
        const SizedBox(height: 16),
        const Text(
          'Capture image to train locally',
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => context.read<InferenceBloc>().add(
                      PickImage(ImageSource.camera),
                    ),
                icon: const Icon(Icons.camera_alt),
                label: const Text('Camera'),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => context.read<InferenceBloc>().add(
                      PickImage(ImageSource.gallery),
                    ),
                icon: const Icon(Icons.photo_library),
                label: const Text('Gallery'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInferenceSection(BuildContext context) {
    return BlocBuilder<InferenceBloc, InferenceState>(
      builder: (context, state) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 15,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              if (state is InferenceImageSelected ||
                  state is InferenceRunning ||
                  state is InferenceResult ||
                  state is InferenceError) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: (state as dynamic).image != null 
                    ? Image.file(
                        (state as dynamic).image,
                        height: 200,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        height: 200,
                        width: double.infinity,
                        color: Colors.grey[200],
                        child: const Icon(Icons.image_not_supported, size: 50, color: Colors.grey),
                      ),
                ),
                const SizedBox(height: 16),
              ],
              if (state is InferenceRunning || state is GlobalExplanationRunning || state is GlobalGradCamRunning || state is GlobalInferenceRunning)
                Column(
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 8),
                    Text(
                      state is GlobalExplanationRunning
                          ? 'Fetching Server Explanation...'
                          : state is GlobalGradCamRunning 
                              ? 'Generating Heatmap...'
                              : state is GlobalInferenceRunning
                                ? 'Running Global Prediction...'
                                : 'Running Local Inference...',
                      style: TextStyle(color: Colors.grey[600], fontSize: 12),
                    ),
                  ],
                )
              else if (state is InferenceResult)
                Column(
                  children: [
                    // Heatmap Display (if available)
                    if (state.heatmapBase64 != null) ...[
                      const Text(
                        'Grad-CAM Heatmap Overlay',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.purple),
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          base64Decode(state.heatmapBase64!),
                          height: 200,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    // Prediction Cards Row
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: Colors.blueAccent.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.blueAccent.withOpacity(0.3)),
                            ),
                            child: Column(
                              children: [
                                const Text('Local Prediction',
                                    style: TextStyle(fontSize: 11, color: Colors.blueAccent)),
                                Text(
                                  state.prediction,
                                  style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blueAccent),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (state.globalPrediction != null) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: Colors.green.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.green.withOpacity(0.3)),
                              ),
                              child: Column(
                                children: [
                                  const Text('Global Prediction',
                                      style: TextStyle(fontSize: 11, color: Colors.green)),
                                  Text(
                                    state.globalPrediction!,
                                    style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green),
                                  ),
                                  Text(
                                    '${(state.globalConfidence! * 100).toStringAsFixed(1)}%',
                                    style: const TextStyle(fontSize: 10, color: Colors.green),
                                  ),
                                  if (state.modelType != null)
                                    Text(
                                      'Model: ${state.modelType}',
                                      style: TextStyle(fontSize: 8, color: Colors.green[700]),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    // Probabilities Breakdown
                    if (state.probabilities != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey[200]!),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Probabilities Breakdown',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            ...state.probabilities!.entries.map((e) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2.0),
                                child: Row(
                                  children: [
                                    SizedBox(width: 70, child: Text(e.key, style: const TextStyle(fontSize: 11))),
                                    Expanded(
                                      child: LinearProgressIndicator(
                                        value: e.value,
                                        backgroundColor: Colors.grey[200],
                                        color: Colors.green,
                                        minHeight: 6,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text('${(e.value * 100).toStringAsFixed(1)}%', 
                                        style: const TextStyle(fontSize: 10)),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ],
                    // XAI Explanation panel
                    if (state.globalExplanation != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.purple.withOpacity(0.07),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.purple.withOpacity(0.25)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Server Explanation',
                                style: TextStyle(fontSize: 12, color: Colors.purple,
                                    fontWeight: FontWeight.bold)),
                            const SizedBox(height: 6),
                            Text(state.globalExplanation!,
                                style: const TextStyle(fontSize: 13)),
                            if (state.globalFeatures != null &&
                                state.globalFeatures!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: state.globalFeatures!
                                    .map((f) => Chip(
                                          label: Text(f,
                                              style: const TextStyle(fontSize: 11)),
                                          backgroundColor:
                                              Colors.purple.withOpacity(0.12),
                                          padding: EdgeInsets.zero,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ))
                                    .toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    // Action Buttons Grid
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 3.5,
                      children: [
                        if (state.globalPrediction == null)
                          ElevatedButton.icon(
                            onPressed: () => context
                                .read<InferenceBloc>()
                                .add(RunGlobalInference()),
                            icon: const Icon(Icons.public, size: 18),
                            label: const Text('Global Predict', style: TextStyle(fontSize: 12)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        if (state.globalExplanation == null)
                          ElevatedButton.icon(
                            onPressed: () => context
                                .read<InferenceBloc>()
                                .add(TestGlobalExplanation()),
                            icon: const Icon(Icons.psychology_alt, size: 18),
                            label: const Text('Explain', style: TextStyle(fontSize: 12)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.purple,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        if (state.heatmapBase64 == null)
                          ElevatedButton.icon(
                            onPressed: () => context
                                .read<InferenceBloc>()
                                .add(GetGradCamHeatmap()),
                            icon: const Icon(Icons.layers, size: 18),
                            label: const Text('Heatmap', style: TextStyle(fontSize: 12)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.indigo,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        OutlinedButton.icon(
                          onPressed: () => context
                              .read<InferenceBloc>()
                              .add(PickImage(ImageSource.camera)),
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Reset', style: TextStyle(fontSize: 12)),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              else if (state is InferenceError)
                Column(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 32),
                    const SizedBox(height: 8),
                    Text(
                      'Failed: ${state.message}',
                      style: const TextStyle(color: Colors.orange, fontSize: 14, fontWeight: FontWeight.w500),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => context.read<InferenceBloc>().add(PickImage(ImageSource.camera)),
                      child: const Text('Try Again'),
                    ),
                  ],
                )
              else if (state is InferenceInitial || state is InferenceModelReady)
                const Text(
                  'Take or pick a photo to detect emotion',
                  style: TextStyle(color: Colors.grey),
                )
              else if (state is InferenceImageSelected)
                Column(
                  children: [
                    ElevatedButton.icon(
                      onPressed: () =>
                          context.read<InferenceBloc>().add(RunInference()),
                      icon: const Icon(Icons.psychology),
                      label: const Text('Run Local Inference'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blueAccent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () => context
                          .read<InferenceBloc>()
                          .add(GetGradCamHeatmap()),
                      icon: const Icon(Icons.layers),
                      label: const Text('Get Grad-CAM Heatmap'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () => context
                          .read<InferenceBloc>()
                          .add(TestGlobalExplanation()),
                      icon: const Icon(Icons.psychology_alt),
                      label: const Text('Get Server Explanation'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.purple,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 16),
              if (state is InferenceInitial || state is InferenceModelReady)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.read<InferenceBloc>().add(
                              PickImage(ImageSource.camera),
                            ),
                        icon: const Icon(Icons.camera_alt),
                        label: const Text('Camera'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.read<InferenceBloc>().add(
                              PickImage(ImageSource.gallery),
                            ),
                        icon: const Icon(Icons.photo_library),
                        label: const Text('Gallery'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildModelStatusSection(BuildContext context) {
    return BlocBuilder<ModelBloc, ModelState>(
      builder: (context, state) {
        String version = 'Unknown';
        bool hasUpdate = false;
        bool isLoading = state is ModelLoading;

        if (state is ModelLoaded) {
          version = state.localVersion;
          hasUpdate = state.hasUpdate;
        }

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 15,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blueAccent.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.psychology,
                  color: Colors.blueAccent,
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'MobileNet Global Model',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Version: $version',
                      style: TextStyle(color: Colors.grey[600], fontSize: 14),
                    ),
                  ],
                ),
              ),
              if (hasUpdate && !isLoading)
                ElevatedButton.icon(
                  onPressed: () => context.read<ModelBloc>().add(UpdateModel()),
                  icon: const Icon(Icons.download, size: 18),
                  label: const Text('Update'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orangeAccent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                )
              else if (isLoading)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                IconButton(
                  onPressed: () => context.read<ModelBloc>().add(UpdateModel()),
                  icon: const Icon(Icons.sync, color: Colors.green, size: 28),
                  tooltip: 'Force Sync Model',
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMetricsGrid(BuildContext context) {
    return BlocBuilder<ModelBloc, ModelState>(
      builder: (context, state) {
        Map<String, dynamic> metrics = {};
        if (state is ModelLoaded) {
          metrics = state.metrics ?? {};
        }

        final accuracy = ((metrics['accuracy'] ?? 0.0) as num).toDouble();
        final f1 = ((metrics['f1_score'] ?? 0.0) as num).toDouble();
        final auc = ((metrics['auc_roc'] ?? 0.0) as num).toDouble();
        final round = metrics['round_id'] ?? 0;


        return GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 1.3,
          children: [
            MetricsCard(
              title: 'Accuracy',
              value: '${(accuracy * 100).toStringAsFixed(1)}%',
              icon: Icons.analytics,
              color: Colors.blue,
            ),
            MetricsCard(
              title: 'F1 Score',
              value: f1.toStringAsFixed(3),
              icon: Icons.equalizer,
              color: Colors.purple,
            ),
            MetricsCard(
              title: 'AUC-ROC',
              value: auc.toStringAsFixed(3),
              icon: Icons.show_chart,
              color: Colors.green,
            ),
            MetricsCard(
              title: 'FL Round',
              value: '$round',
              icon: Icons.loop,
              color: Colors.orange,
            ),
            MetricsCard(
              title: 'Avg Latency',
              value: '${((metrics['avg_latency'] ?? 0.0) as num).toStringAsFixed(1)}ms',
              icon: Icons.speed,
              color: Colors.teal,
            ),
            MetricsCard(
              title: 'Total Comm',
              value: '${((metrics['total_comm'] ?? 0.0) as num).toStringAsFixed(1)}MB',
              icon: Icons.sync_alt,
              color: Colors.indigo,
            ),
          ],
        );
      },
    );
  }

  Widget _buildAuditLogs(BuildContext context) {
    final auditService = context.read<AuditService>();
    final logs = auditService.getLogs();

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxHeight: 300),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: logs.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(20.0),
                child: Text('No logs yet', style: TextStyle(color: Colors.grey)),
              ),
            )
          : ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.all(12),
              itemCount: logs.length,
              separatorBuilder: (context, index) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final log = logs[index];
                Color statusColor = Colors.blue;
                if (log.status == 'Success') statusColor = Colors.green;
                if (log.status == 'Failed') statusColor = Colors.red;

                return ListTile(
                  dense: true,
                  leading: Text(
                    log.timestamp.split(' ').last,
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                  title: Text(
                    log.action,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  subtitle: Text(
                    log.details,
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      log.status,
                      style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                );
              },
            ),
    );
  }

}

class _ModeButton extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _ModeButton({
    required this.title,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? Colors.blueAccent : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? Colors.white : Colors.grey,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
