import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Pelukis objek latar sebuah tema di layar Pilih tema (lihat
/// [AppThemeOption.object]). Menerima palet yang sedang tampil, jadi ikut
/// berganti warna saat tema dipratinjau.
typedef ThemeObjectPainter = CustomPainter Function(AppColors colors);

/// Objek bawaan: satu lingkaran besar berwarna [AppColors.yellowBorder2],
/// berdiameter sekitar 140% lebar layar dan berpusat di kanan bawah
/// sehingga terpotong tepi layar.
CustomPainter circleObject(AppColors colors) => _CirclePainter(colors);

/// Objek Parvata: deretan puncak gunung geometris yang saling menumpuk,
/// warna datar tanpa gradasi.
CustomPainter parvataObject(AppColors colors) => _ParvataPainter(colors);

/// Objek Gründorf. PLACEHOLDER: desainnya masih dibuat; sementara bukit
/// hijau polos di bawah. Ganti isi [_GrundorfPainter.paint] saat desain final
/// tersedia.
CustomPainter grundorfObject(AppColors colors) => _GrundorfPainter(colors);

class _CirclePainter extends CustomPainter {
  final AppColors colors;
  const _CirclePainter(this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      Offset(size.width * 0.87, size.height * 0.83),
      size.width * 0.7,
      Paint()..color = colors.yellowBorder2,
    );
  }

  @override
  bool shouldRepaint(_CirclePainter old) => old.colors != colors;
}

class _ParvataPainter extends CustomPainter {
  final AppColors colors;
  const _ParvataPainter(this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Satu puncak: segitiga dari kaki kiri ke kaki kanan di dasar layar.
    void peak(double apexX, double apexY, double leftX, double rightX, Color color) {
      final path = Path()
        ..moveTo(leftX * w, h)
        ..lineTo(apexX * w, apexY * h)
        ..lineTo(rightX * w, h)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }

    // Dari yang terjauh ke yang terdekat; puncak depan lebih rendah supaya
    // siluet belakang tetap terlihat di atasnya.
    peak(0.80, 0.46, 0.28, 1.35, colors.ink.withValues(alpha: 0.14));
    peak(0.30, 0.53, -0.25, 0.86, colors.cardWarm);
    peak(0.62, 0.64, 0.16, 1.08, colors.yellow);
    peak(0.10, 0.75, -0.32, 0.52, colors.orange);
  }

  @override
  bool shouldRepaint(_ParvataPainter old) => old.colors != colors;
}

class _GrundorfPainter extends CustomPainter {
  final AppColors colors;
  const _GrundorfPainter(this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Dua bukit landai bertumpuk; yang depan lebih pekat.
    canvas.drawOval(Rect.fromLTRB(-0.5 * w, 0.66 * h, 1.1 * w, 1.3 * h), Paint()..color = colors.yellowBorder2);
    canvas.drawOval(Rect.fromLTRB(0.15 * w, 0.74 * h, 1.7 * w, 1.35 * h), Paint()..color = colors.yellow);
  }

  @override
  bool shouldRepaint(_GrundorfPainter old) => old.colors != colors;
}
