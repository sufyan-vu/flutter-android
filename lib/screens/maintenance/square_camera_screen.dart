import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

class SquareCameraScreen extends StatefulWidget {
  const SquareCameraScreen({super.key});

  @override
  State<SquareCameraScreen> createState() => _SquareCameraScreenState();
}

class _SquareCameraScreenState extends State<SquareCameraScreen> {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];

  bool _initializing = true;
  bool _capturing = false;
  String? _error;
  int _cameraIndex = 0;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      setState(() {
        _initializing = true;
        _error = null;
      });

      await _controller?.dispose();
      _controller = null;

      _cameras = await availableCameras();

      if (_cameras.isEmpty) {
        throw Exception('No camera was found on this device.');
      }

      if (_cameraIndex >= _cameras.length) {
        _cameraIndex = 0;
      }

      final controller = CameraController(
        _cameras[_cameraIndex],
        ResolutionPreset.high,
        enableAudio: false,
      );

      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _initializing = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _initializing = false;
      });
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _capturing) return;

    final currentDirection = _cameras[_cameraIndex].lensDirection;

    final nextIndex = _cameras.indexWhere(
      (camera) => camera.lensDirection != currentDirection,
    );

    if (nextIndex == -1) return;

    _cameraIndex = nextIndex;
    await _initializeCamera();
  }

  Future<void> _capturePhoto() async {
    final controller = _controller;

    if (controller == null || !controller.value.isInitialized || _capturing) {
      return;
    }

    setState(() => _capturing = true);

    try {
      final captured = await controller.takePicture();
      final bytes = await captured.readAsBytes();

      // Crop and encode the image away from the UI thread.
      final squareBytes = await compute(_makeSquareJpeg, bytes);

      final originalFile = File(captured.path);
      final outputPath =
          '${originalFile.parent.path}/square_${DateTime.now().microsecondsSinceEpoch}.jpg';

      final outputFile = File(outputPath);
      await outputFile.writeAsBytes(squareBytes, flush: true);

      if (!mounted) return;

      Navigator.pop(context, outputFile.path);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not capture photograph: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _capturing = false);
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: const Color(0xFF244B70),
        foregroundColor: Colors.white,
        title: const Text('Take Photograph'),
        actions: [
          IconButton(
            onPressed: _switchCamera,
            icon: const Icon(Icons.flip_camera_android),
            tooltip: 'Switch camera',
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: _initializing
              ? const CircularProgressIndicator(color: Colors.white)
              : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                )
              : controller == null
              ? const Text(
                  'Camera unavailable',
                  style: TextStyle(color: Colors.white),
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Position the subject inside the square',
                      style: TextStyle(color: Colors.white, fontSize: 14),
                    ),
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: ClipRect(
                          child: FittedBox(
                            fit: BoxFit.cover,
                            child: SizedBox(
                              width: controller.value.previewSize!.width,
                              height: controller.value.previewSize!.height,
                              child: CameraPreview(controller),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    GestureDetector(
                      onTap: _capturing ? null : _capturePhoto,
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 5),
                        ),
                        child: _capturing
                            ? const Padding(
                                padding: EdgeInsets.all(20),
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.camera_alt,
                                color: Colors.white,
                                size: 34,
                              ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

// Runs in a separate isolate so large photographs do not freeze the UI.
Uint8List _makeSquareJpeg(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);

  if (decoded == null) {
    throw Exception('The camera image could not be processed.');
  }

  final oriented = img.bakeOrientation(decoded);

  final side = min(oriented.width, oriented.height);
  final x = (oriented.width - side) ~/ 2;
  final y = (oriented.height - side) ~/ 2;

  final square = img.copyCrop(oriented, x: x, y: y, width: side, height: side);

  return Uint8List.fromList(img.encodeJpg(square, quality: 90));
}
