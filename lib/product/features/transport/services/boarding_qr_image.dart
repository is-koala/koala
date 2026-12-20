import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:koala/product/constants/app_colors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Basılı servis QR'ının yazdırılabilir PNG'si (#231). Ekrandakiyle aynı
/// içerik ve düzeltme seviyesi; beyaz zemin ve dört modüllük sessiz bölge
/// kâğıtta okuyucunun kenarı bulması için.
abstract final class BoardingQrImage {
  static const double defaultSize = 1024;

  /// QR standardının istediği en az boşluk, modül cinsinden.
  static const int _quietZoneModules = 4;

  static Future<Uint8List> png(String uri, {double size = defaultSize}) async {
    final painter = QrPainter(
      data: uri,
      version: QrVersions.auto,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
      gapless: true,
      eyeStyle: const QrEyeStyle(
        eyeShape: QrEyeShape.square,
        color: AppColors.qrForeground,
      ),
      dataModuleStyle: const QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square,
        color: AppColors.qrForeground,
      ),
    );
    final moduleCount = QrValidator.validate(
      data: uri,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
    ).qrCode!.moduleCount;
    final margin =
        size * _quietZoneModules / (moduleCount + 2 * _quietZoneModules);
    final codeSize = size - 2 * margin;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawRect(
        Rect.fromLTWH(0, 0, size, size),
        Paint()..color = AppColors.qrBackground,
      )
      ..translate(margin, margin);
    painter.paint(canvas, Size.square(codeSize));

    final image = await recorder.endRecording().toImage(
      size.toInt(),
      size.toInt(),
    );
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }
}
