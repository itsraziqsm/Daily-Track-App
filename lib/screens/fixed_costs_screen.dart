import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/finance.dart';
import '../providers/finance_provider.dart';
import '../theme/app_theme.dart';
import '../utils/number_format.dart';
import '../widgets/finance_rows.dart';
import '../widgets/finance_sheets.dart';
import '../widgets/proof_field.dart';
import '../widgets/section_parts.dart';
import '../widgets/segmented_switch.dart';
import '../widgets/sheet_parts.dart';

/// Pengeluaran tetap dan cicilan bulan [month], dibuka dengan mengetuk kartu
/// dompet di tab Keuangan. Bulan yang sudah lewat hanya bisa dilihat.
class FixedCostsScreen extends StatefulWidget {
  final Month month;
  const FixedCostsScreen({super.key, required this.month});

  @override
  State<FixedCostsScreen> createState() => _FixedCostsScreenState();
}

class _FixedCostsScreenState extends State<FixedCostsScreen> {
  /// 0 pengeluaran tetap, 1 cicilan.
  int _tab = 0;

  /// Arah geser saat tab berganti: 1 dari kanan, -1 dari kiri.
  double _tabDir = 1;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final finance = context.watch<FinanceProvider>();
    final month = widget.month;
    final isCurrent = month == finance.currentMonth;
    final fixed = finance.fixedIn(month);
    final installments = finance.installmentsIn(month);
    final debts = finance.debtsIn(month);
    final installmentSummary = finance.installmentSummaryOf(month);
    final fixedTotal = fixed.fold(0.0, (a, r) => a + r.amount);
    final monthLabel = DateFormat('MMMM yyyy', 'id_ID').format(month.start);

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        title: Text(
          'Tetap & cicilan',
          style: TextStyle(fontFamily: AppFonts.title, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: c.ink),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 4, 22, 30),
        children: [
          Text(
            isCurrent ? monthLabel.toUpperCase() : '${monthLabel.toUpperCase()} · HANYA LIHAT',
            style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: c.inkMuted),
          ),
          const SizedBox(height: 12),
      SegmentedSwitch(
        labels: const ['Pengeluaran tetap', 'Cicilan'],
        index: _tab,
        onChanged: (i) => setState(() {
          _tabDir = i > _tab ? 1 : -1;
          _tab = i;
        }),
      ),
      const SizedBox(height: 12),
      _TabTotal(
        label: 'Total',
        value: _tab == 0
            ? '${formatRupiah(fixedTotal)} / bulan'
            : '${formatRupiah(installmentSummary.perMonth)} / bulan'
                '${installmentSummary.remaining > 0 ? ' · sisa ${formatRupiahShort(installmentSummary.remaining)}' : ''}',
      ),
      const SizedBox(height: 10),
      ClipRect(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [...previous, if (current != null) current],
          ),
          // Tab baru masuk dari arah yang dituju, tab lama keluar ke sisi
          // sebaliknya.
          transitionBuilder: (child, animation) {
            final incoming = child.key == ValueKey(_tab);
            final x = incoming ? _tabDir : -_tabDir;
            return SlideTransition(
              position: Tween(begin: Offset(x, 0), end: Offset.zero).animate(animation),
              child: child,
            );
          },
          child: KeyedSubtree(
            key: ValueKey(_tab),
            child: _tab == 0
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final r in fixed)
                        Builder(builder: (context) {
                          final status = _status(finance, r, month, isCurrent);
                          final paid = finance.isPaid(r, month);
                          return FinanceRow(
                            leading: r.category,
                            title: r.title,
                            subtitle: status?.$1,
                            subtitleColor: status == null ? null : dueColor(c, paid, status.$2),
                            amount: formatRupiah(r.amount),
                            proof: finance.paymentProof(r, month),
                            trailing: PaidCheck(paid: paid, onTap: isCurrent ? () => _togglePaid(context, finance, r) : null),
                            onTap: isCurrent ? () => showRecurringSheet(context, expense: r) : null,
                          );
                        }),
                      if (isCurrent)
                        FinanceAddRow(label: 'Tambah pengeluaran tetap', onTap: () => showRecurringSheet(context))
                      else if (fixed.isEmpty)
                        const SectionHint('Tidak ada pengeluaran tetap di bulan ini.'),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final r in installments)
                        _InstallmentCard.bound(
                          expense: r,
                          month: month,
                          proof: finance.paymentProof(r, month),
                          status: _status(finance, r, month, isCurrent),
                          paidThisMonth: finance.isPaid(r, month),
                          onTogglePaid: isCurrent && !r.from.isAfter(month) ? () => _togglePaid(context, finance, r) : null,
                          onTap: isCurrent ? () => showInstallmentSheet(context, installment: r) : null,
                        ),
                      for (final d in debts)
                        _InstallmentCard.debt(
                          debt: d,
                          paid: finance.paidOf(d, by: month),
                          onTap: isCurrent ? () => showDebtSheet(context, debt: d) : null,
                        ),
                      if (isCurrent)
                        FinanceAddRow(label: 'Tambah cicilan', onTap: () => showInstallmentSheet(context))
                      else if (installments.isEmpty && debts.isEmpty)
                        const SectionHint('Tidak ada cicilan di bulan ini.'),
                    ],
                  ),
          ),
        ),
      ),
        ],
      ),
    );
  }
}

/// Label status bayar/jatuh tempo dan apakah perlu perhatian. Bulan yang
/// sudah lewat hanya menampilkan "Sudah dibayar".
(String, bool)? _status(FinanceProvider finance, RecurringExpense r, Month month, bool isCurrent) {
  if (!isCurrent) return finance.isPaid(r, month) ? ('Sudah dibayar', false) : null;
  final info = finance.dueInfo(r);
  return info == null ? null : (info.label, info.urgent);
}

/// Centang cepat "sudah dibayar bulan ini". Mencabut centang yang punya
/// bukti meminta konfirmasi karena buktinya ikut terhapus.
Future<void> _togglePaid(BuildContext context, FinanceProvider finance, RecurringExpense r) async {
  final m = finance.currentMonth;
  final paid = finance.isPaid(r, m);
  if (paid && finance.paymentProof(r, m) != null) {
    final choice = await showConfirmDialog(
      context,
      title: 'Batalkan tanda dibayar?',
      message: 'Gambar bukti bayar "${r.title}" bulan ini ikut terhapus.',
      actions: const {'undo': 'Batalkan tanda'},
    );
    if (choice == null) return;
  }
  await finance.setPaid(r, m, paid: !paid);
}

/// Total tab yang aktif, tepat di bawah saklar.
class _TabTotal extends StatelessWidget {
  final String label;
  final String value;
  const _TabTotal({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Text(label.toUpperCase(), style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: c.inkMuted)),
          const SizedBox(width: 10),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(
                value,
                key: ValueKey(value),
                textAlign: TextAlign.right,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: c.ink),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu cicilan: terikat (nominal per bulan, bertenor atau tidak) atau
/// tidak terikat (utang yang dibayar kapan saja).
class _InstallmentCard extends StatelessWidget {
  final String title;
  final String amount;
  final String? amountSuffix;

  /// Bagian yang sudah terbayar, 0–1; null bila tidak ada patokannya.
  final double? progress;
  final String detail;
  final String? trailingDetail;
  final bool done;
  final bool payable;

  /// Bukti bayar bulan ini (cicilan terikat).
  final String? proof;

  /// Status jatuh tempo (label, perlu perhatian); null bila tidak ada.
  final (String, bool)? status;
  final bool paid;

  /// Centang "sudah dibayar"; null bila tidak bisa (utang, bulan lewat).
  final VoidCallback? onTogglePaid;
  final bool showPaidCheck;
  final VoidCallback? onTap;

  const _InstallmentCard({
    required this.title,
    required this.amount,
    this.amountSuffix,
    required this.progress,
    required this.detail,
    this.trailingDetail,
    this.done = false,
    this.payable = false,
    this.proof,
    this.status,
    this.paid = false,
    this.onTogglePaid,
    this.showPaidCheck = false,
    this.onTap,
  });

  factory _InstallmentCard.bound({
    required RecurringExpense expense,
    required Month month,
    String? proof,
    (String, bool)? status,
    bool paidThisMonth = false,
    VoidCallback? onTogglePaid,
    VoidCallback? onTap,
  }) {
    final tenor = expense.tenor;
    final paid = expense.paidMonthsBy(month);
    final last = expense.until;
    final lastLabel = last == null ? null : DateFormat('MMM yyyy', 'id_ID').format(last.start);
    if (tenor == null) {
      return _InstallmentCard(
        title: expense.title,
        amount: formatRupiah(expense.amount),
        amountSuffix: '/bln',
        progress: null,
        detail: 'Bulan ke-$paid · tanpa tenor',
        trailingDetail: onTap == null ? null : 'Isi tenor',
        proof: proof,
        status: status,
        paid: paidThisMonth,
        onTogglePaid: onTogglePaid,
        showPaidCheck: true,
        onTap: onTap,
      );
    }
    final remaining = expense.remainingAfter(month)!;
    final done = remaining <= 0;
    return _InstallmentCard(
      title: expense.title,
      amount: formatRupiah(expense.amount),
      amountSuffix: '/bln',
      progress: paid / tenor,
      detail: done ? '$paid/$tenor bulan · lunas bulan ini' : '$paid/$tenor bulan · sisa ${formatRupiahShort(remaining)}',
      trailingDetail: done ? null : 'sampai $lastLabel',
      done: done,
      proof: proof,
      status: status,
      paid: paidThisMonth,
      onTogglePaid: onTogglePaid,
      showPaidCheck: true,
      onTap: onTap,
    );
  }

  factory _InstallmentCard.debt({required Debt debt, required double paid, VoidCallback? onTap}) {
    final done = paid >= debt.total;
    return _InstallmentCard(
      title: debt.title,
      amount: formatRupiah(debt.total),
      progress: debt.total <= 0 ? 1 : (paid / debt.total).clamp(0.0, 1.0),
      detail: done ? 'Lunas · terbayar ${formatRupiahShort(paid)}' : 'Terbayar ${formatRupiahShort(paid)} dari ${formatRupiahShort(debt.total)}',
      trailingDetail: 'Tidak terikat',
      done: done,
      payable: !done && onTap != null,
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: done ? c.yellowBg : c.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: done ? c.yellowBorder : c.lineSoft2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (done) ...[
                  Icon(LucideIcons.badgeCheck, size: 16, color: c.yellowInk2),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: c.ink)),
                ),
                if (proof != null) ProofBadge(name: proof!) else const SizedBox(width: 8),
                Text.rich(
                  TextSpan(
                    text: amount,
                    children: [
                      if (amountSuffix != null)
                        TextSpan(text: amountSuffix, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.inkMuted)),
                    ],
                  ),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: c.ink),
                ),
                if (payable) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: c.orange, borderRadius: BorderRadius.circular(99)),
                    child: Text('Bayar', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: c.onOrange)),
                  ),
                ],
                if (showPaidCheck) ...[
                  const SizedBox(width: 10),
                  PaidCheck(paid: paid, onTap: onTogglePaid),
                ],
              ],
            ),
            if (progress != null) ...[
              const SizedBox(height: 9),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  color: done ? c.successInkOr(c.yellowInk2) : c.progressOr(c.orange),
                  backgroundColor: c.progressTrack,
                ),
              ),
            ],
            const SizedBox(height: 7),
            Row(
              children: [
                Expanded(
                  child: Text(detail, style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w700, color: done ? c.yellowInk3 : c.inkMuted)),
                ),
                if (trailingDetail != null)
                  Text(trailingDetail!, style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w600, color: c.inkMuted2)),
              ],
            ),
            if (status case (final label, final urgent)) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(paid ? LucideIcons.circleCheck : LucideIcons.calendarClock, size: 13, color: dueColor(c, paid, urgent)),
                  const SizedBox(width: 5),
                  Text(label, style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w800, color: dueColor(c, paid, urgent))),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

