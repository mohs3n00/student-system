import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:ui_kit/ui_kit.dart';

class TeacherLinkStudentScannerScreen extends StatefulWidget {
  const TeacherLinkStudentScannerScreen({super.key});

  @override
  State<TeacherLinkStudentScannerScreen> createState() => _TeacherLinkStudentScannerScreenState();
}

class _TeacherLinkStudentScannerScreenState extends State<TeacherLinkStudentScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    facing: CameraFacing.back,
    torchEnabled: false,
  );

  bool _isProcessing = false;
  bool _isTorchOn = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleBarcode(BarcodeCapture capture) async {
    if (_isProcessing) return;

    final barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final code = barcodes.first.rawValue;
    if (code == null || code.trim().isEmpty) return;

    setState(() => _isProcessing = true);
    
    // Slight delay for better UX and preventing multiple rapid scans
    await Future.delayed(const Duration(milliseconds: 300));
    
    if (mounted) {
      Navigator.pop(context, code);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('مسح رمز لتسجيل طالب', style: AppTypography.pageTitle.copyWith(color: Colors.white, fontSize: 16)),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _handleBarcode,
          ),
          
          // Scanner Target Box
          Center(
            child: Container(
              width: 230,
              height: 230,
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.white.withOpacity(0.85),
                  width: 2.5,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: _isProcessing
                  ? const Center(child: CircularProgressIndicator(color: Colors.white))
                  : null,
            ),
          ),
          
          // Torch and Switch Camera Controls
          Positioned(
            top: 24,
            left: 24,
            child: CircleAvatar(
              backgroundColor: Colors.black.withOpacity(0.6),
              child: IconButton(
                icon: Icon(
                  _isTorchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                  color: _isTorchOn ? Colors.amber : Colors.white,
                ),
                onPressed: () {
                  _controller.toggleTorch();
                  setState(() => _isTorchOn = !_isTorchOn);
                },
              ),
            ),
          ),
          Positioned(
            top: 24,
            right: 24,
            child: CircleAvatar(
              backgroundColor: Colors.black.withOpacity(0.6),
              child: IconButton(
                icon: const Icon(Icons.flip_camera_ios_rounded, color: Colors.white),
                onPressed: () => _controller.switchCamera(),
              ),
            ),
          ),

          // Instruction Text
          Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.7),
                  borderRadius: AppRadius.fullRadius,
                ),
                child: Text(
                  'قم بتوجيه الكاميرا لمسح الرمز الفارغ',
                  style: AppTypography.caption.copyWith(color: Colors.white, fontSize: 13),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
