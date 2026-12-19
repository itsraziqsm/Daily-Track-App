import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_theme.dart';
import 'proof_field.dart';

// Baris daftar di layar-layar Keuangan.

/// Baris catatan: label kiri (tanggal/kategori), judul, subjudul, jumlah.
class FinanceRow extends StatelessWidget {
  final String leading;
  final String title;
  final String? subtitle;

  /// Warna [subtitle]; bawaan abu.
  final Color? subtitleColor;
  final String amount;
  final bool positive;

  /// Widget di ujung kanan, mis. tombol tanda sudah dibayar.
  final Widget? trailing;

  /// Nama file bukti; menampilkan ikon yang bisa diketuk untuk melihatnya.
  final String? proof;
  final VoidCallback? onTap;

  const FinanceRow({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    this.subtitleColor,
    required this.amount,
    this.positive = false,
    this.proof,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.lineSoft2),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 74,
              child: Text(leading, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w700, color: c.inkMuted)),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: c.ink)),
                  if (subtitle != null)
                    Text(subtitle!, style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w700, color: subtitleColor ?? c.inkMuted2)),
                ],
              ),
            ),
            if (proof != null) ProofBadge(name: proof!) else const SizedBox(width: 8),
            Text(amount, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: positive ? c.yellowInk2 : c.ink)),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          ],
        ),
      ),
    );
  }
}

/// Tombol tambah bergaris di bawah daftar.
class FinanceAddRow extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const FinanceAddRow({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: c.lineSoft, width: 1.5)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.plus, size: 15, color: c.inkMuted),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.inkMuted)),
          ],
        ),
      ),
    );
  }
}

/// Tombol bulat "sudah dibayar bulan ini" di baris pengeluaran tetap dan
/// kartu cicilan. Mati (null [onTap]) untuk bulan yang hanya bisa dilihat.
class PaidCheck extends StatelessWidget {
  final bool paid;
  final VoidCallback? onTap;
  const PaidCheck({super.key, required this.paid, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final on = c.successInkOr(c.yellowInk2);
    return Semantics(
      button: onTap != null,
      checked: paid,
      label: paid ? 'Sudah dibayar' : 'Tandai sudah dibayar',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: paid ? on : Colors.transparent,
              border: Border.all(color: paid ? on : c.line, width: 1.6),
            ),
            child: paid ? Icon(LucideIcons.check, size: 15, color: c.card) : null,
          ),
        ),
      ),
    );
  }
}

/// Warna teks status jatuh tempo.
Color dueColor(AppColors c, bool paid, bool urgent) => paid ? c.successInkOr(c.yellowInk2) : (urgent ? c.warningInk : c.inkMuted2);
