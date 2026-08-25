import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:typed_data';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:gal/gal.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_fonts/google_fonts.dart';

class QRExportService {
  static Future<ui.Image?> _loadAppLogo() async {
    try {
      final ByteData data = await rootBundle.load('assets/branding/hodori_logo.png');
      final Uint8List bytes = data.buffer.asUint8List();
      final ui.Codec codec = await ui.instantiateImageCodec(bytes, targetWidth: 160, targetHeight: 160);
      final ui.FrameInfo fi = await codec.getNextFrame();
      return fi.image;
    } catch (e) {
      debugPrint('Error loading logo: $e');
      return null;
    }
  }

  /// Exports QR codes for a list of students, zips them, and returns the zip path.
  static Future<String> exportGroupQRCodes(String groupName, List<Map<String, dynamic>> students, {String? teacherName}) async {
    final appLogo = await _loadAppLogo();
    final safeGroupName = groupName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    
    Directory groupDir;
    if (Platform.isAndroid) {
      final appDir = Directory('/storage/emulated/0/Download/StudentSystem');
      if (!await appDir.exists()) {
        await appDir.create(recursive: true);
      }
      groupDir = Directory('${appDir.path}/$safeGroupName');
    } else {
      final tempDir = await getTemporaryDirectory();
      groupDir = Directory('${tempDir.path}/$safeGroupName');
    }

    if (await groupDir.exists()) {
      await groupDir.delete(recursive: true);
    }
    await groupDir.create(recursive: true);

    // Pre-load Cairo font so it can be rendered on the Canvas
    await GoogleFonts.pendingFonts([GoogleFonts.cairo()]);

    for (var student in students) {
      final name = student['full_name'] ?? 'Unknown';
      final qrToken = student['qr_token'];
      if (qrToken == null) continue;

      final qrValidationResult = QrValidator.validate(
        data: qrToken,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.H, // Higher error correction for better look
      );
      final qrCode = qrValidationResult.qrCode;
      if (qrCode == null) continue;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final size = const Size(1000, 1500); // Higher resolution
      
      _drawStudentCard(canvas, size, qrCode, name, student['grade'] ?? '', appLogo, teacherName: teacherName);
      
      final picture = recorder.endRecording();
      final image = await picture.toImage(size.width.toInt(), size.height.toInt());
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final buffer = byteData!.buffer.asUint8List();

      final safeName = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
      final finalName = safeName.isEmpty ? 'Student_${student['id']}' : safeName;
      final file = File('${groupDir.path}/$finalName.png');
      await file.writeAsBytes(buffer, flush: true);
    }

    return groupDir.path;
  }

  /// Exports QR codes for selected students as images directly to the Gallery.
  static Future<void> exportStudentsQRCodesToGallery(List<Map<String, dynamic>> students, {String? teacherName}) async {
    final appLogo = await _loadAppLogo();
    final tempDir = await getTemporaryDirectory();
    
    // Pre-load Cairo font so it can be rendered on the Canvas
    await GoogleFonts.pendingFonts([GoogleFonts.cairo()]);
    
    for (var student in students) {
      final name = student['full_name'] ?? 'Unknown';
      final qrToken = student['qr_token'];
      if (qrToken == null) continue;

      final qrValidationResult = QrValidator.validate(
        data: qrToken,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.L,
      );
      final qrCode = qrValidationResult.qrCode;
      if (qrCode == null) continue;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final size = const Size(1000, 1500);
      
      final isEmptyCode = student['status'] == 'pending_registration';
      _drawStudentCard(canvas, size, qrCode, name, student['grade'] ?? '', appLogo, teacherName: teacherName, isEmptyCode: isEmptyCode);
      
      final picture = recorder.endRecording();
      final image = await picture.toImage(size.width.toInt(), size.height.toInt());
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final buffer = byteData!.buffer.asUint8List();

      final safeName = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
      final finalName = safeName.isEmpty ? 'Student_${student['id']}' : safeName;
      final file = File('${tempDir.path}/$finalName.png');
      await file.writeAsBytes(buffer, flush: true);

      try {
        final hasAccess = await Gal.hasAccess(toAlbum: true);
        if (!hasAccess) {
          await Gal.requestAccess(toAlbum: true);
        }
        await Gal.putImageBytes(buffer, name: 'QR_$finalName');
      } catch (e) {
        debugPrint('Error saving to gallery: $e');
      }
    }
  }

  static void _drawStudentCard(
    ui.Canvas canvas,
    ui.Size size,
    QrCode qrCode,
    String name,
    String grade,
    ui.Image? appLogo,
    {String? teacherName, bool isEmptyCode = false}
  ) {
    // 1. Pure White Background
    final bgPaint = Paint()..color = const Color(0xFFFFFFFF);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    // 2. Elegant Top Accent Bar
    final topBarPaint = Paint()..color = const Color(0xFF059669); // Primary Green
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 30), topBarPaint);

    // 3. Subtle background pattern/border (Inner Frame)
    final framePaint = Paint()
      ..color = const Color(0xFFF3F4F6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(40, 70, size.width - 80, size.height - 110),
        const Radius.circular(30),
      ),
      framePaint,
    );

    // 4. Header Texts
    _drawText(
      canvas,
      'نظام حضوري لإدارة الطلاب',
      center: Offset(size.width / 2, 140),
      width: size.width - 100,
      fontSize: 32,
      color: const Color(0xFF6B7280), // Gray 500
      fontWeight: FontWeight.w600,
    );
    _drawText(
      canvas,
      isEmptyCode ? 'بطاقة طالب (فارغة)' : 'بطاقة تعريف الطالب',
      center: Offset(size.width / 2, 210),
      width: size.width - 100,
      fontSize: 55,
      color: const Color(0xFF111827), // Gray 900
      fontWeight: FontWeight.w900,
    );

    // 5. Light Gray Container for QR
    final qrBgSize = size.width * 0.65;
    final qrBgRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.45),
      width: qrBgSize,
      height: qrBgSize,
    );
    
    final qrBgPaint = Paint()..color = const Color(0xFFF9FAFB); // Very light gray
    final qrShadowPaint = Paint()
      ..color = const Color(0x0A000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20);
    
    canvas.drawRRect(
      RRect.fromRectAndRadius(qrBgRect.translate(0, 15), const Radius.circular(40)),
      qrShadowPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(qrBgRect, const Radius.circular(40)),
      qrBgPaint,
    );

    // 6. Draw QR Code
    final qrSize = qrBgSize - 100;
    final qrX = (size.width - qrSize) / 2;
    final qrY = qrBgRect.top + 50;
    
    final painter = QrPainter.withQr(
      qr: qrCode,
      color: const Color(0xFF059669), // Primary Green QR for identity
      emptyColor: const Color(0x00FFFFFF), // Transparent background for QR itself
      gapless: true,
    );
    canvas.save();
    canvas.translate(qrX, qrY);
    painter.paint(canvas, Size(qrSize, qrSize));
    canvas.restore();

    // 7. Draw Student Name or Empty Box
    if (isEmptyCode) {
      final boxPaint = Paint()
        ..color = const Color(0xFFE5E7EB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      
      final boxRect = Rect.fromCenter(
        center: Offset(size.width / 2, qrBgRect.bottom + 140),
        width: size.width * 0.7,
        height: 120,
      );
      
      // Draw dotted/dashed-like feel or just rounded rect
      canvas.drawRRect(
        RRect.fromRectAndRadius(boxRect, const Radius.circular(16)),
        boxPaint,
      );

      _drawText(
        canvas,
        'الاسم:',
        center: Offset(boxRect.right - 60, boxRect.center.dy),
        width: 100,
        fontSize: 36,
        color: const Color(0xFF9CA3AF),
        fontWeight: FontWeight.w600,
      );
    } else {
      _drawText(
        canvas,
        name,
        center: Offset(size.width / 2, qrBgRect.bottom + 100),
        width: size.width - 160,
        fontSize: 65,
        color: const Color(0xFF111827),
        fontWeight: FontWeight.w800,
      );

      // 8. Draw Student Grade
      if (grade.isNotEmpty) {
        _drawText(
          canvas,
          grade,
          center: Offset(size.width / 2, qrBgRect.bottom + 180),
          width: size.width - 160,
          fontSize: 42,
          color: const Color(0xFF6B7280),
          fontWeight: FontWeight.w600,
        );
      }
    }
    
    // 9. Footer Divider and Teacher Name
    final linePaint = Paint()..color = const Color(0xFFE5E7EB)..strokeWidth = 3;
    canvas.drawLine(
      Offset(size.width * 0.2, size.height - 180),
      Offset(size.width * 0.8, size.height - 180),
      linePaint,
    );
    
    if (teacherName != null && teacherName.isNotEmpty) {
      _drawText(
        canvas,
        'إشراف المعلم: $teacherName',
        center: Offset(size.width / 2, size.height - 150),
        width: size.width - 100,
        fontSize: 32,
        color: const Color(0xFF059669), // Green Accent for Teacher
        fontWeight: FontWeight.w700,
      );
    }
    
    _drawText(
      canvas,
      'يرجى إبراز هذه البطاقة عند الدخول',
      center: Offset(size.width / 2, size.height - 100),
      width: size.width - 100,
      fontSize: 28,
      color: const Color(0xFF9CA3AF),
      fontWeight: FontWeight.w500,
    );

    // 10. Draw Logo
    if (appLogo != null) {
      // Scale logo to fit nicely
      final logoMaxHeight = 70.0;
      final scale = logoMaxHeight / appLogo.height;
      final logoWidth = appLogo.width * scale;
      
      final logoX = (size.width - logoWidth) / 2;
      final logoY = size.height - 75; // Position at the very bottom
      
      canvas.save();
      canvas.translate(logoX, logoY);
      canvas.scale(scale);
      canvas.drawImage(appLogo, Offset.zero, Paint());
      canvas.restore();
    }
  }

  static void _drawText(
    ui.Canvas canvas,
    String text, {
    required Offset center,
    required double width,
    required double fontSize,
    required Color color,
    FontWeight fontWeight = FontWeight.normal,
  }) {
    final paragraphStyle = ui.ParagraphStyle(
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
    );
    final textStyle = ui.TextStyle(
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontFamily: GoogleFonts.cairo().fontFamily, // Applying Cairo font correctly via GoogleFonts
    );
    final paragraphBuilder = ui.ParagraphBuilder(paragraphStyle)
      ..pushStyle(textStyle)
      ..addText(text);
    final paragraph = paragraphBuilder.build();
    paragraph.layout(ui.ParagraphConstraints(width: width));
    
    canvas.drawParagraph(
      paragraph,
      Offset(center.dx - (width / 2), center.dy - (paragraph.height / 2)),
    );
  }
}
