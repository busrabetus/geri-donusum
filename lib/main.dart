import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:flutter_vision/flutter_vision.dart';

late List<CameraDescription> cameras;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    cameras = await availableCameras();
  } catch (e) {
    print("Kamera bulunamadı: $e");
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Geri Dönüşüm Atığı Sınıflandırma',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  CameraController? controller;
  late FlutterVision vision;
  List<Map<String, dynamic>> results = [];
  bool isLoaded = false;
  bool isDetecting = false;

  @override
  void initState() {
    super.initState();
    initEverything();
  }

  Future<void> initEverything() async {
    print("Vision başlatılıyor...");
    vision = FlutterVision();

    try {
      print("Model yükleniyor...");
      await vision.loadYoloModel(
        modelPath: 'assets/best_float32.tflite',
        labels: 'assets/label.txt',
        modelVersion: "yolov8",
        numThreads: 1,
        useGpu: false,
      );
      print("Model yüklendi! Kamera başlatılıyor...");

      controller = CameraController(cameras[0], ResolutionPreset.high);
      await controller!.initialize();
      print("Kamera hazır!");

      setState(() { isLoaded = true; });
    } catch (e) {
      print("HATA ÇIKTI: $e");
    }
  }

  void toggleDetection() async {
    if (controller == null || !controller!.value.isInitialized) return;

    if (isDetecting) {
      await controller!.stopImageStream();
      setState(() {
        isDetecting = false;
        results = [];
      });
    } else {
      setState(() => isDetecting = true);
      await controller!.startImageStream((CameraImage image) async {
        if (!isDetecting) return;

        final result = await vision.yoloOnFrame(
          bytesList: image.planes.map((plane) => plane.bytes).toList(),
          imageHeight: image.height,
          imageWidth: image.width,
          iouThreshold: 0.4,
          confThreshold: 0.4,
          classThreshold: 0.5,
        );

        if (result.isNotEmpty) {
          setState(() {
            results = result;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    controller?.dispose();
    vision.closeYoloModel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!isLoaded || controller == null) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 20),
              Text("Kamera ve Model Yükleniyor..."),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text("Geri Dönüşüm Tanıma")),
      body: Stack(
        children: [
          Positioned.fill(child: CameraPreview(controller!)),
          ...displayBoxes(MediaQuery.of(context).size),
          Positioned(
            bottom: 50,
            left: 0,
            right: 0,
            child: Center(
              child: ElevatedButton.icon(
                onPressed: toggleDetection,
                icon: Icon(isDetecting ? Icons.stop : Icons.camera_alt),
                label: Text(isDetecting ? "Durdur" : "Taramayı Başlat"),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  backgroundColor: isDetecting ? Colors.red.shade100 : Colors.green.shade100,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> displayBoxes(Size screen) {
    if (results.isEmpty || controller == null) return [];

    final previewSize = controller!.value.previewSize!;
    final previewH = previewSize.height;
    final previewW = previewSize.width;

    final scaleX = screen.width / previewH;
    final scaleY = screen.height / previewW;

    final scale = scaleX > scaleY ? scaleX : scaleY;

    final offsetX = (screen.width - previewH * scale) / 2;
    final offsetY = (screen.height - previewW * scale) / 2;

    return results.map((result) {
      final box = result["box"];

      double left = box[0] * scale + offsetX;
      double top = box[1] * scale + offsetY;
      double width = (box[2] - box[0]) * scale;
      double height = (box[3] - box[1]) * scale;

      return Positioned(
        left: left,
        top: top,
        width: width,
        height: height,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.red, width: 2),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Align(
            alignment: Alignment.topLeft,
            child: Container(
              color: Colors.red,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                "${result["tag"]} ${(box[4] * 100).toStringAsFixed(0)}%",
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ),
        ),
      );
    }).toList();
  }

}