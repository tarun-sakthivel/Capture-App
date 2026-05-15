import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'core/services/api_service.dart';
import 'core/services/audit_service.dart';
import 'core/services/model_manager.dart';
import 'core/services/tflite_service.dart';
import 'core/services/flower_service.dart';
import 'features/dashboard/bloc/model_bloc.dart';
import 'features/dashboard/bloc/inference_bloc.dart';
import 'features/dashboard/view/dashboard_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Local Storage
  await Hive.initFlutter();

  // Initialize Services
  final auditService = AuditService();
  await auditService.init();

  final apiService = ApiService();
  final flowerService = FlowerService(apiService);
  final modelManager = ModelManager(apiService);
  final tfliteService = TFLiteService();

  runApp(
    MyApp(
      modelManager: modelManager,
      tfliteService: tfliteService,
      apiService: apiService,
      flowerService: flowerService,
      auditService: auditService,
    ),
  );
}

class MyApp extends StatelessWidget {
  final ModelManager modelManager;
  final TFLiteService tfliteService;
  final ApiService apiService;
  final FlowerService flowerService;
  final AuditService auditService;

  const MyApp({
    super.key,
    required this.modelManager,
    required this.tfliteService,
    required this.apiService,
    required this.flowerService,
    required this.auditService,
  });

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: modelManager),
        RepositoryProvider.value(value: tfliteService),
        RepositoryProvider.value(value: apiService),
        RepositoryProvider.value(value: flowerService),
        RepositoryProvider.value(value: auditService),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (context) =>
                ModelBloc(modelManager, auditService)..add(InitializeModel()),
          ),
          BlocProvider(
            create: (context) => InferenceBloc(
              tfliteService,
              apiService,
              flowerService,
              modelManager,
              auditService,
            ),
          ),
        ],
        child: MaterialApp(
          title: 'Emotion AI',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            primarySwatch: Colors.blue,
            useMaterial3: true,
            fontFamily: 'Inter',
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.blueAccent,
              surface: const Color(0xFFF8F9FB),
            ),
          ),
          home: const DashboardPage(),
        ),
      ),
    );
  }
}
