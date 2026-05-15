class AppConstants {
  // --- Network ---
  static const String serverIp =
      '10.205.224.189'; // Replace with YOUR_SERVER_IP
  static const String baseUrl = 'http://$serverIp:8000';
  static const String apiPrefix = '/api/v1';
  static const String flowerStatusUrl =
      '$baseUrl$apiPrefix/model/flower-status';

  // --- gRPC (Flower) ---
  static const String grpcHost = serverIp;
  static const int grpcPort = 8080;
  static const bool useSSL = false;

  static const String wsMetricsUrl = 'ws://$serverIp:8000/ws/metrics';

  // --- Hive Box Names ---
  static const String modelBoxName = 'model_box';

  // --- Hive Keys ---
  static const String modelVersionKey = 'model_version';
  static const String localModelPathKey = 'local_model_path';
  static const String metricsKey = 'metrics';
  static const String privacyKey = 'privacy_info';

  // --- MobileNet / Inference ---
  static const int inputSize = 224;

  // --- Emotion Labels (3-class) ---
  static const List<String> labels = ['anger', 'fear', 'sad'];
}
