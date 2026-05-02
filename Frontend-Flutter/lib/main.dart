import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EmotionApp());
}

class EmotionApp extends StatelessWidget {
  const EmotionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: "Emotion AI",
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: const EmotionHomePage(),
    );
  }
}

// Định nghĩa các trạng thái của App
enum AppState { idle, loading, result, error }

class EmotionHomePage extends StatefulWidget {
  const EmotionHomePage({super.key});

  @override
  State<EmotionHomePage> createState() => _EmotionHomePageState();
}

class _EmotionHomePageState extends State<EmotionHomePage> {
  CameraController? _cameraController;

  AppState appState = AppState.idle;
  String emotion = "Đang chờ ảnh...";
  String emoji = "📷";
  Color emotionColor = Colors.white70;
  double confidence = 0.0; // Biến lưu riêng % độ tin cậy
  String errorMessage = "";
  File? _capturedImage;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  void _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => errorMessage = "Không tìm thấy camera!");
        return;
      }

      CameraDescription selectedCamera = cameras.firstWhere(
            (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      _cameraController = CameraController(selectedCamera, ResolutionPreset.medium);

      await _cameraController!.initialize();
      if (!mounted) return;
      setState(() {});
    } catch (e) {
      setState(() => errorMessage = "Lỗi khởi tạo Camera.\n$e");
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  void captureAndAnalyze() async {
    if (appState == AppState.loading) return;

    if (_capturedImage != null) {
      setState(() {
        _capturedImage = null;
        appState = AppState.idle;
        emotion = "Đang chờ ảnh...";
        emoji = "📷";
        confidence = 0.0;
        emotionColor = Colors.white70;
      });
      return;
    }

    if (_cameraController == null || !_cameraController!.value.isInitialized) return;

    try {
      final XFile image = await _cameraController!.takePicture();

      setState(() {
        _capturedImage = File(image.path);
        appState = AppState.loading;
      });

      var uri = Uri.parse('http://10.0.2.2:5000/analyze');
      var request = http.MultipartRequest('POST', uri);
      request.files.add(await http.MultipartFile.fromPath('image', image.path));

      var response = await request.send();
      final responseData = await response.stream.bytesToString();
      final result = jsonDecode(responseData);

      setState(() {
        appState = AppState.result;

        // Lấy đúng độ tin cậy từ API
        confidence = (result['confidence'] as num?)?.toDouble() ?? 0.0;
        String rawEmotion = result['raw'] ?? '';

        switch (rawEmotion) {
          case 'happy':
            emotion = "Vui vẻ";
            emoji = "😄";
            emotionColor = Colors.greenAccent;
            break;
          case 'sad':
            emotion = "Buồn bã";
            emoji = "😢";
            emotionColor = Colors.blueAccent;
            break;
          case 'surprise':
            emotion = "Ngạc nhiên";
            emoji = "😲";
            emotionColor = Colors.orangeAccent;
            break;
          default:
            emotion = "Không rõ";
            emoji = "🧐";
            emotionColor = Colors.white70;
        }
      });
    } catch (e) {
      setState(() {
        appState = AppState.error;
        emotion = "Lỗi kết nối!";
        emoji = "⚠️";
        emotionColor = Colors.redAccent;
        confidence = 0.0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isLoading = appState == AppState.loading;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Column(
                  children: [
                    const Text(
                      "AI EMOTION SCANNER",
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 1.5, color: Colors.white),
                    ),
                    const SizedBox(height: 25),

                    /// --- KHUNG CAMERA CÓ OVERLAY SCAN ---
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.black45,
                            border: Border.all(color: Colors.cyanAccent.withOpacity(0.4), width: 2),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _capturedImage != null
                                  ? Image.file(_capturedImage!, fit: BoxFit.cover)
                                  : (_cameraController != null && _cameraController!.value.isInitialized)
                                  ? CameraPreview(_cameraController!)
                                  : const Center(child: CircularProgressIndicator(color: Colors.cyanAccent)),

                              // Khung viền Overlay Scan (Giống app thật)
                              if (_capturedImage == null)
                                Center(
                                  child: Container(
                                    width: 240,
                                    height: 300,
                                    decoration: BoxDecoration(
                                      border: Border.all(color: Colors.cyanAccent.withOpacity(0.6), width: 2),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                ),

                              if (isLoading)
                                Container(
                                  color: Colors.black54,
                                  child: const Center(child: CircularProgressIndicator(color: Colors.cyanAccent)),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    /// --- RESULT CARD NÂNG CẤP ---
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: appState == AppState.result ? emotionColor.withOpacity(0.6) : Colors.white24),
                      ),
                      child: Column(
                        children: [
                          const Text("KẾT QUẢ PHÂN TÍCH", style: TextStyle(color: Colors.white54, fontSize: 12, letterSpacing: 2)),
                          const SizedBox(height: 12),
                          Text(emoji, style: const TextStyle(fontSize: 42)),
                          const SizedBox(height: 8),
                          Text(
                            emotion,
                            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: emotionColor),
                          ),
                          const SizedBox(height: 6),
                          // Chỉ hiển thị độ tin cậy nếu có kết quả thành công
                          if (appState == AppState.result)
                            const Text(
                              "Hoàn tất quét khuôn mặt bằng AI",
                              style: TextStyle(color: Colors.white60, fontSize: 14, fontStyle: FontStyle.italic),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 25),

                    /// --- NÚT BẤM CÓ ANIMATION ---
                    GestureDetector(
                      onTap: captureAndAnalyze,
                      child: AnimatedScale(
                        scale: isLoading ? 0.9 : 1.0, // Hiệu ứng lún nút khi nhấn
                        duration: const Duration(milliseconds: 150),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          height: 70,
                          width: 70,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: isLoading
                                  ? [Colors.grey.shade700, Colors.grey.shade900]
                                  : [Colors.cyanAccent, Colors.blueAccent],
                            ),
                            boxShadow: [
                              BoxShadow(color: isLoading ? Colors.transparent : Colors.cyanAccent.withOpacity(0.5), blurRadius: 20)
                            ],
                          ),
                          child: Icon(
                            _capturedImage != null ? Icons.refresh : Icons.camera_alt,
                            size: 32,
                            color: isLoading ? Colors.white54 : Colors.black,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}