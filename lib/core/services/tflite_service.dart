import 'dart:io';
import 'dart:typed_data';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;
import 'package:logger/logger.dart';
import '../constants/constants.dart';

class TFLiteService {
  Interpreter? _interpreter;
  final Logger _logger = Logger();

  bool get isModelLoaded => _interpreter != null;

  Future<void> loadModel(String path) async {
    try {
      _logger.i('Loading model from: $path');
      _interpreter = Interpreter.fromFile(File(path));
      _logger.i('Model loaded successfully');
    } catch (e) {
      _logger.e('loadModel Error: $e');
      rethrow;
    }
  }

  /// Run inference on an image file
  Future<String> predictEmotion(File imageFile) async {
    if (_interpreter == null) {
      throw Exception('Model not loaded');
    }

    try {
      // 1. Preprocess the image
      final input = _preprocessImage(imageFile);

      // 2. Prepare output buffer dynamically based on model
      final outputTensor = _interpreter!.getOutputTensors().first;
      var output = List.filled(
        outputTensor.shape.reduce((a, b) => a * b),
        0.0,
      ).reshape(outputTensor.shape);

      // 3. Run inference
      final inputReshaped = input.reshape([
        1,
        AppConstants.inputSize,
        AppConstants.inputSize,
        3,
      ]);
      _interpreter!.run(inputReshaped, output);

      // 4. Post-process results
      final results = List<double>.from(output[0]);
      int maxIndex = 0;
      double maxValue = -1.0;
      for (int i = 0; i < results.length; i++) {
        if (results[i] > maxValue) {
          maxValue = results[i];
          maxIndex = i;
        }
      }

      return AppConstants.labels[maxIndex];
    } catch (e) {
      _logger.e('predictEmotion Error: $e');
      rethrow;
    }
  }

  /// Helper to resize and normalize image for MobileNet
  Float32List _preprocessImage(File imageFile) {
    final bytes = imageFile.readAsBytesSync();
    final image = img.decodeImage(bytes);
    if (image == null) throw Exception('Unable to decode image');

    final resized = img.copyResize(
      image,
      width: AppConstants.inputSize,
      height: AppConstants.inputSize,
    );

    // Create a 1D list for the input buffer [1, 224, 224, 3]
    final buffer = Float32List(
      1 * AppConstants.inputSize * AppConstants.inputSize * 3,
    );
    int pixelIndex = 0;

    for (int y = 0; y < AppConstants.inputSize; y++) {
      for (int x = 0; x < AppConstants.inputSize; x++) {
        final pixel = resized.getPixel(x, y);
        // Normalize to [-1, 1] for MobileNetV2.
        buffer[pixelIndex++] = (pixel.r / 127.5) - 1.0;
        buffer[pixelIndex++] = (pixel.g / 127.5) - 1.0;
        buffer[pixelIndex++] = (pixel.b / 127.5) - 1.0;
      }
    }

    return buffer;
  }

  void dispose() {
    _interpreter?.close();
  }
}
