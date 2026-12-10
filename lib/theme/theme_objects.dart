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

// ---- Placeholder ----
// Objek di bawah ini PLACEHOLDER: bentuk datar sederhana supaya tiap tema
// sudah punya slot sendiri. Ganti fungsi `_draw…`-nya saat desain final
// tersedia; tidak ada bagian lain yang perlu diubah.

/// Objek Sol. PLACEHOLDER: matahari, dua lingkaran sepusat di kanan bawah.
CustomPainter solObject(AppColors colors) => _DrawPainter(colors, _drawSol);

/// Objek Luna. PLACEHOLDER: bulan sabit dan beberapa bintang.
CustomPainter lunaObject(AppColors colors) => _DrawPainter(colors, _drawLuna);

/// Objek Soren. PLACEHOLDER: tiga lapis ombak di bawah.
CustomPainter sorenObject(AppColors colors) => _DrawPainter(colors, _drawSoren);

/// Objek Imperium. PLACEHOLDER: deretan pilar di atas undakan.
CustomPainter imperiumObject(AppColors colors) => _DrawPainter(colors, _drawImperium);

/// Objek Abyssus. PLACEHOLDER: lapisan laut dalam dan gelembung.
CustomPainter abyssusObject(AppColors colors) => _DrawPainter(colors, _drawAbyssus);

typedef _Draw = void Function(Canvas canvas, double w, double h, AppColors c);

/// Pelukis yang menjalankan satu fungsi gambar dengan palet aktif.
class _DrawPainter extends CustomPainter {
  final AppColors colors;
  final _Draw draw;
  const _DrawPainter(this.colors, this.draw);

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size.width, size.height, colors);

  @override
  bool shouldRepaint(_DrawPainter old) => old.colors != colors || old.draw != draw;
}

Paint _fill(Color color) => Paint()..color = color;

void _drawSol(Canvas canvas, double w, double h, AppColors c) {
  final center = Offset(w * 0.87, h * 0.83);
  canvas.drawCircle(center, w * 0.7, _fill(c.yellowBorder2));
  canvas.drawCircle(center, w * 0.46, _fill(c.yellow));
}

void _drawLuna(Canvas canvas, double w, double h, AppColors c) {
  // Sabit: lingkaran dikurangi lingkaran yang digeser ke kanan atas, jadi
  // lengkung kirinya yang tampil.
  final moon = Path.combine(
    PathOperation.difference,
    Path()..addOval(Rect.fromCircle(center: Offset(w * 0.74, h * 0.84), radius: w * 0.6)),
    Path()..addOval(Rect.fromCircle(center: Offset(w * 0.98, h * 0.76), radius: w * 0.58)),
  );
  canvas.drawPath(moon, _fill(c.yellowBorder2));
  for (final (x, y, r) in [(0.12, 0.16, 3.0), (0.86, 0.2, 2.5), (0.2, 0.86, 2.5), (0.08, 0.62, 2.0)]) {
    canvas.drawCircle(Offset(w * x, h * y), r, _fill(c.yellow));
  }
}

void _drawSoren(Canvas canvas, double w, double h, AppColors c) {
  // Satu lapis ombak: garis bergelombang dari kiri ke kanan, diisi ke bawah.
  void wave(double y, double amp, double phase, Color color) {
    final path = Path()..moveTo(-w, h);
    // Satu gelombang ekstra di tiap sisi supaya pergeseran fase tidak
    // menyisakan tepi miring.
    const waves = 3;
    final seg = w / waves;
    path.lineTo(phase * seg - seg, h * y);
    for (var i = -1; i <= waves; i++) {
      final x0 = i * seg + phase * seg;
      path.quadraticBezierTo(x0 + seg / 4, h * y - amp, x0 + seg / 2, h * y);
      path.quadraticBezierTo(x0 + seg * 3 / 4, h * y + amp, x0 + seg, h * y);
    }
    path
      ..lineTo(2 * w, h)
      ..close();
    canvas.drawPath(path, _fill(color));
  }

  wave(0.70, 14, 0, c.yellowBorder2);
  wave(0.80, 12, -0.25, c.orange.withValues(alpha: 0.35));
  wave(0.90, 10, -0.5, c.orange.withValues(alpha: 0.6));
}

void _drawImperium(Canvas canvas, double w, double h, AppColors c) {
  final stone = _fill(c.yellowBorder2);
  // Atap segitiga, balok, pilar, lalu undakan.
  canvas.drawPath(
    Path()
      ..moveTo(w * 0.02, h * 0.6)
      ..lineTo(w * 0.5, h * 0.52)
      ..lineTo(w * 0.98, h * 0.6)
      ..close(),
    stone,
  );
  canvas.drawRect(Rect.fromLTRB(w * 0.02, h * 0.6, w * 0.98, h * 0.625), _fill(c.yellow));
  const pillars = 5;
  final gap = w * 0.96 / pillars;
  for (var i = 0; i < pillars; i++) {
    final x = w * 0.02 + gap * i + gap * 0.25;
    canvas.drawRect(Rect.fromLTRB(x, h * 0.625, x + gap * 0.5, h * 0.88), stone);
  }
  canvas.drawRect(Rect.fromLTRB(0, h * 0.88, w, h * 0.92), _fill(c.yellow));
  canvas.drawRect(Rect.fromLTRB(0, h * 0.92, w, h), stone);
}

void _drawAbyssus(Canvas canvas, double w, double h, AppColors c) {
  // Tiga lapisan laut makin dalam makin pekat, lalu gelembung naik.
  canvas.drawOval(Rect.fromLTRB(-0.4 * w, 0.62 * h, 1.4 * w, 1.4 * h), _fill(c.yellowBorder2));
  canvas.drawOval(Rect.fromLTRB(-0.3 * w, 0.74 * h, 1.3 * w, 1.4 * h), _fill(c.orange.withValues(alpha: 0.35)));
  canvas.drawOval(Rect.fromLTRB(-0.2 * w, 0.86 * h, 1.2 * w, 1.4 * h), _fill(c.orange.withValues(alpha: 0.6)));
  for (final (x, y, r) in [(0.1, 0.5, 6.0), (0.14, 0.43, 4.0), (0.9, 0.36, 5.0), (0.86, 0.3, 3.0), (0.12, 0.36, 2.5)]) {
    canvas.drawCircle(Offset(w * x, h * y), r, _fill(c.yellow.withValues(alpha: 0.7)));
  }
}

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
