import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/finance.dart';
import '../providers/finance_provider.dart';
import '../services/proof_storage.dart';
import '../theme/app_theme.dart';
import '../utils/number_format.dart';
import '../utils/rupiah_input.dart';
import 'proof_field.dart';
import 'segmented_switch.dart';
import 'sheet_parts.dart';
import 'toggle_row.dart';

Future<void> _show(BuildContext context, Widget sheet) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => sheet,
    );

/// Kolom jumlah rupiah dengan pemisah ribuan otomatis.
class _RupiahField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool autofocus;

  const _RupiahField({required this.controller, required this.onChanged, this.autofocus = false});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return TextField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      inputFormatters: [RupiahInputFormatter()],
      onChanged: onChanged,
      decoration: sheetInputDecoration(c, '0').copyWith(
        prefixText: 'Rp ',
        prefixStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c.inkMuted),
      ),
      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c.ink),
    );
  }
}

String _initial(double? v) => v == null || v == 0 ? '' : formatNumber(v);

/// Label tombol simpan yang mati karena bukti belum siap; null bila siap.
String? _proofHint(ProofController p) => p.busy ? 'Memproses gambar…' : (p.ready ? null : 'Tambahkan gambar bukti');

/// Kotak tanggal jatuh tempo bulanan; null berarti tidak diatur.
class _DueDayField extends StatelessWidget {
  final int? value;
  final ValueChanged<int?> onChanged;
  const _DueDayField({required this.value, required this.onChanged});

  Future<void> _pick(BuildContext context) async {
    final c = AppColors.of(context);
    // 0 berarti "tanpa jatuh tempo"; null berarti dibatalkan.
    final picked = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Tanggal jatuh tempo', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c.ink)),
        content: SizedBox(
          width: 300,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var d = 1; d <= 31; d++)
                    InkWell(
                      key: ValueKey('due-$d'),
                      borderRadius: BorderRadius.circular(99),
                      onTap: () => Navigator.of(context).pop(d),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: d == value ? c.orange : null,
                          border: Border.all(color: d == value ? c.orange : c.lineSoft),
                        ),
                        child: Text('$d', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: d == value ? c.onOrange : c.ink)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Bulan yang lebih pendek memakai tanggal terakhirnya.',
                style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w600, color: c.inkMuted2),
              ),
            ],
          ),
        ),
        actions: [
          if (value != null)
            TextButton(
              onPressed: () => Navigator.of(context).pop(0),
              child: Text('Tanpa jatuh tempo', style: TextStyle(color: c.warningInk, fontWeight: FontWeight.w700)),
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Batal', style: TextStyle(color: c.inkMuted, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (picked != null) onChanged(picked == 0 ? null : picked);
  }

  @override
  Widget build(BuildContext context) {
    return SheetFieldBox(
      label: 'Jatuh tempo · pengingat H-2 dan hari H',
      value: value == null ? 'Tidak diatur' : 'Tiap tanggal $value',
      onTap: () => _pick(context),
    );
  }
}

/// "Sudah dibayar bulan ini", dengan bukti opsional saat menyala.
class _PaidSection extends StatelessWidget {
  final Month month;
  final bool paid;
  final VoidCallback onToggle;
  final ProofController proof;
  const _PaidSection({required this.month, required this.paid, required this.onToggle, required this.proof});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ToggleRow(
          label: 'Sudah dibayar ${DateFormat('MMMM', 'id_ID').format(month.start)}',
          sub: 'Pengingat jatuh tempo bulan ini berhenti',
          value: paid,
          onTap: onToggle,
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: paid
              ? Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: ProofField(controller: proof, sub: 'Struk atau bukti transfer bulan ini'),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// Status bayar bulan berjalan di sheet pengeluaran tetap dan cicilan.
class _PaidState {
  final RecurringExpense expense;
  final bool initiallyPaid;
  bool paid;
  final ProofController proof;

  _PaidState(FinanceProvider finance, this.expense, VoidCallback onChange)
      : initiallyPaid = finance.isPaid(expense, finance.currentMonth),
        paid = finance.isPaid(expense, finance.currentMonth),
        proof = ProofController(existing: finance.paymentProof(expense, finance.currentMonth))..addListener(onChange);

  bool get ready => !paid || proof.ready;

  /// Menyimpan status bayar untuk [saved] (baris yang berlaku bulan ini).
  Future<void> save(FinanceProvider finance, RecurringExpense saved) async {
    final edit = paid ? proof.edit : const ProofEdit.keep();
    if (paid == initiallyPaid && edit.isKeep && saved.id == expense.id) return;
    await finance.setPaid(saved, finance.currentMonth, paid: paid, proof: edit);
  }

  void dispose() => proof.dispose();
}

/// Mencatat atau menyunting pengeluaran tidak tetap / pemasukan lain.
Future<void> showFinanceEntrySheet(BuildContext context, {required FinanceEntryKind kind, required DateTime date, FinanceEntry? entry}) =>
    _show(context, _EntrySheet(kind: entry?.kind ?? kind, date: entry?.date ?? date, entry: entry));

class _EntrySheet extends StatefulWidget {
  final FinanceEntryKind kind;
  final DateTime date;
  final FinanceEntry? entry;
  const _EntrySheet({required this.kind, required this.date, this.entry});

  @override
  State<_EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends State<_EntrySheet> {
  late final _amount = TextEditingController(text: _initial(widget.entry?.amount));
  late final _note = TextEditingController(text: widget.entry?.note ?? '');
  late DateTime _date = widget.date;
  late String _category = widget.entry?.category ?? ExpenseCategories.all.first;
  late final _proof = ProofController(existing: widget.entry?.proof)..addListener(_refresh);

  bool get _isExpense => widget.kind == FinanceEntryKind.expense;
  bool get _valid => (parseRupiah(_amount.text) ?? 0) > 0 && (!_isExpense || _proof.ready);

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _proof.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final finance = context.read<FinanceProvider>();
    final note = _note.text.trim();
    final entry = FinanceEntry(
      id: widget.entry?.id ?? 0,
      kind: widget.kind,
      date: _date,
      amount: parseRupiah(_amount.text)!,
      category: _isExpense ? _category : null,
      note: note.isEmpty ? null : note,
      debtId: widget.entry?.debtId,
    );
    if (widget.entry == null) {
      await finance.addEntry(entry, proof: _isExpense ? _proof.newBytes : null);
    } else {
      await finance.updateEntry(entry, proof: _isExpense ? _proof.edit : const ProofEdit.keep());
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final finance = context.read<FinanceProvider>();
    final choice = await showConfirmDialog(
      context,
      title: 'Hapus catatan ini?',
      message: '${formatRupiah(widget.entry!.amount)} pada ${DateFormat('d MMMM yyyy', 'id_ID').format(widget.entry!.date)} akan dihapus.',
      actions: const {'delete': 'Hapus'},
    );
    if (choice == null) return;
    await finance.deleteEntry(widget.entry!);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isNew = widget.entry == null;
    return SheetScaffold(
      children: [
        SheetTitle(
          _isExpense ? (isNew ? 'Catat pengeluaran' : 'Edit pengeluaran') : (isNew ? 'Pemasukan lain' : 'Edit pemasukan'),
          subtitle: _isExpense ? 'Pengeluaran tidak tetap, mis. makan atau bensin' : 'Di luar gaji, mis. bonus atau freelance',
        ),
        const SizedBox(height: 14),
        _RupiahField(controller: _amount, autofocus: isNew, onChanged: (_) => setState(() {})),
        const SizedBox(height: 9),
        TextField(
          controller: _note,
          decoration: sheetInputDecoration(c, _isExpense ? 'Catatan, mis. makan siang (opsional)' : 'Sumber, mis. bonus proyek (opsional)'),
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.ink),
        ),
        if (_isExpense) ...[
          const SizedBox(height: 16),
          const SheetLabel('KATEGORI'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final cat in ExpenseCategories.all) SheetChip(label: cat, selected: _category == cat, onTap: () => setState(() => _category = cat)),
            ],
          ),
        ],
        const SizedBox(height: 16),
        const SheetLabel('TANGGAL'),
        SheetFieldBox(label: 'Tanggal', value: DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(_date), onTap: _pickDate),
        if (_isExpense) ...[
          const SizedBox(height: 16),
          ProofField(controller: _proof),
        ],
        const SizedBox(height: 20),
        SheetPrimaryButton(label: 'Simpan', disabledLabel: _proofHint(_proof) ?? 'Isi jumlahnya', onTap: _valid ? _save : null),
        if (!isNew) ...[
          const SizedBox(height: 10),
          SheetSecondaryButton(label: 'Hapus catatan', destructive: true, onTap: _delete),
        ],
      ],
    );
  }
}

/// Menambah atau menyunting pengeluaran tetap bulanan.
Future<void> showRecurringSheet(BuildContext context, {RecurringExpense? expense}) => _show(context, _RecurringSheet(expense: expense));

class _RecurringSheet extends StatefulWidget {
  final RecurringExpense? expense;
  const _RecurringSheet({this.expense});

  @override
  State<_RecurringSheet> createState() => _RecurringSheetState();
}

class _RecurringSheetState extends State<_RecurringSheet> {
  late final _title = TextEditingController(text: widget.expense?.title ?? '');
  late final _amount = TextEditingController(text: _initial(widget.expense?.amount));
  late String _category = widget.expense?.category ?? 'Tempat tinggal';
  late int? _dueDay = widget.expense?.dueDay;

  /// Status bayar bulan ini; hanya untuk pengeluaran yang sudah tersimpan.
  _PaidState? _paid;

  @override
  void initState() {
    super.initState();
    final e = widget.expense;
    if (e != null) _paid = _PaidState(context.read<FinanceProvider>(), e, () => setState(() {}));
  }

  bool get _valid => _title.text.trim().isNotEmpty && (parseRupiah(_amount.text) ?? 0) > 0 && (_paid?.ready ?? true);

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _paid?.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final finance = context.read<FinanceProvider>();
    final base = widget.expense ?? RecurringExpense(title: '', category: _category, amount: 0, from: finance.currentMonth);
    final saved = await finance.saveRecurring(base.copyWith(
      title: _title.text.trim(),
      amount: parseRupiah(_amount.text),
      category: _category,
      dueDay: _dueDay,
      clearDueDay: _dueDay == null,
    ));
    await _paid?.save(finance, saved);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _stop() async {
    final finance = context.read<FinanceProvider>();
    final e = widget.expense!;
    final choice = await showConfirmDialog(
      context,
      title: 'Hentikan pengeluaran ini?',
      message: '"${e.title}" tidak dihitung lagi mulai bulan ini. Bulan-bulan sebelumnya tetap tercatat.',
      actions: const {'stop': 'Hentikan'},
    );
    if (choice == null) return;
    await finance.stopRecurring(e);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isNew = widget.expense == null;
    return SheetScaffold(
      children: [
        SheetTitle(
          isNew ? 'Pengeluaran tetap' : 'Edit pengeluaran tetap',
          subtitle: isNew
              ? 'Dihitung otomatis tiap bulan mulai bulan ini, mis. kos, cicilan, langganan'
              : 'Mengubah jumlah berlaku mulai bulan ini; bulan-bulan sebelumnya tidak berubah',
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _title,
          autofocus: isNew,
          onChanged: (_) => setState(() {}),
          decoration: sheetInputDecoration(c, 'Nama, mis. Kos'),
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.ink),
        ),
        const SizedBox(height: 9),
        _RupiahField(controller: _amount, onChanged: (_) => setState(() {})),
        const SizedBox(height: 16),
        const SheetLabel('KATEGORI'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final cat in ExpenseCategories.all) SheetChip(label: cat, selected: _category == cat, onTap: () => setState(() => _category = cat)),
          ],
        ),
        const SizedBox(height: 16),
        const SheetLabel('JATUH TEMPO'),
        _DueDayField(value: _dueDay, onChanged: (d) => setState(() => _dueDay = d)),
        if (_paid != null) ...[
          const SizedBox(height: 16),
          _PaidSection(
            month: context.read<FinanceProvider>().currentMonth,
            paid: _paid!.paid,
            onToggle: () => setState(() => _paid!.paid = !_paid!.paid),
            proof: _paid!.proof,
          ),
        ],
        const SizedBox(height: 20),
        SheetPrimaryButton(
          label: 'Simpan',
          disabledLabel: (_paid != null && _paid!.paid ? _proofHint(_paid!.proof) : null) ?? 'Isi nama dan jumlahnya',
          onTap: _valid ? _save : null,
        ),
        if (!isNew) ...[
          const SizedBox(height: 10),
          SheetSecondaryButton(label: 'Hentikan mulai bulan ini', destructive: true, onTap: _stop),
        ],
      ],
    );
  }
}

String _monthLabel(Month m) => DateFormat('MMMM yyyy', 'id_ID').format(m.start);

/// Menambah cicilan, atau menyunting cicilan terikat ([installment]) maupun
/// utang tidak terikat ([debt]).
Future<void> showInstallmentSheet(BuildContext context, {RecurringExpense? installment, Debt? debt}) =>
    _show(context, _InstallmentSheet(installment: installment, debt: debt));

class _InstallmentSheet extends StatefulWidget {
  final RecurringExpense? installment;
  final Debt? debt;
  const _InstallmentSheet({this.installment, this.debt});

  @override
  State<_InstallmentSheet> createState() => _InstallmentSheetState();
}

class _InstallmentSheetState extends State<_InstallmentSheet> {
  static const _tenorPresets = [3, 6, 12, 24];

  late bool _bound = widget.debt == null;
  late final _title = TextEditingController(text: widget.installment?.title ?? widget.debt?.title ?? '');
  late final _amount = TextEditingController(text: _initial(widget.installment?.amount));
  late final _total = TextEditingController(text: _initial(widget.debt?.total));
  late final _tenor = TextEditingController(text: widget.installment?.tenor?.toString() ?? '');
  late Month _from;
  late int? _dueDay = widget.installment?.dueDay;

  /// Status bayar cicilan terikat bulan ini; null bila cicilannya baru atau
  /// belum mulai.
  _PaidState? _paid;

  @override
  void initState() {
    super.initState();
    final finance = context.read<FinanceProvider>();
    _from = widget.installment?.from ?? finance.currentMonth;
    final e = widget.installment;
    if (e != null && !e.from.isAfter(finance.currentMonth)) {
      _paid = _PaidState(finance, e, () => setState(() {}));
    }
  }

  /// Menyimpan status bayar bulan ini.
  Future<void> _savePaid(FinanceProvider finance, RecurringExpense saved) async {
    await _paid?.save(finance, saved);
  }

  bool get _isNew => widget.installment == null && widget.debt == null;
  int? get _tenorValue {
    final n = int.tryParse(_tenor.text.trim());
    return n == null || n <= 0 ? null : n;
  }

  bool get _valid {
    if (_title.text.trim().isEmpty) return false;
    if (_paid != null && !_paid!.ready) return false;
    return _bound ? (parseRupiah(_amount.text) ?? 0) > 0 : (parseRupiah(_total.text) ?? 0) > 0;
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _total.dispose();
    _tenor.dispose();
    _paid?.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final finance = context.read<FinanceProvider>();
    final title = _title.text.trim();
    if (_bound) {
      final tenor = _tenorValue;
      final saved = await finance.saveRecurring(RecurringExpense(
        id: widget.installment?.id ?? 0,
        title: title,
        category: widget.installment?.category ?? 'Cicilan & utang',
        amount: parseRupiah(_amount.text)!,
        from: _from,
        until: tenor == null ? null : _from.plus(tenor - 1),
        installment: true,
        dueDay: _dueDay,
      ));
      await _savePaid(finance, saved);
    } else {
      final total = parseRupiah(_total.text)!;
      final d = widget.debt;
      await finance.saveDebt(d == null ? Debt(title: title, total: total, createdAt: finance.today) : d.copyWith(title: title, total: total));
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _markPaid() async {
    // Bukti dinyalakan tapi gambarnya belum ada: tombol simpan sudah memberi
    // tahu, jadi di sini cukup tidak melakukan apa-apa.
    if (_paid?.ready == false) return;
    final finance = context.read<FinanceProvider>();
    final e = widget.installment!;
    final choice = await showConfirmDialog(
      context,
      title: 'Lunasi dan akhiri?',
      message: '"${e.title}" dihitung sampai bulan ini saja, lalu berhenti.',
      actions: const {'paid': 'Lunasi'},
    );
    if (choice == null) return;
    await _savePaid(finance, e);
    await finance.markInstallmentPaid(e);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final finance = context.read<FinanceProvider>();
    final bound = widget.installment;
    final choice = await showConfirmDialog(
      context,
      title: bound != null ? 'Hapus cicilan ini?' : 'Hapus utang ini?',
      message: bound != null
          ? '"${bound.title}" dihapus dari semua bulan, termasuk bulan-bulan yang sudah lewat. Pakai "Tandai lunas" bila cicilannya sudah selesai.'
          : '"${widget.debt!.title}" dihapus. Pembayaran yang sudah dicatat tetap tercatat sebagai pengeluaran.',
      actions: const {'delete': 'Hapus'},
    );
    if (choice == null) return;
    if (bound != null) {
      await finance.deleteRecurring(bound);
    } else {
      await finance.deleteDebt(widget.debt!);
    }
    if (mounted) Navigator.of(context).pop();
  }

  Widget _monthStepper(AppColors c, Month now) {
    Widget arrow(IconData icon, String tooltip, VoidCallback? onTap) => IconButton(
          tooltip: tooltip,
          visualDensity: VisualDensity.compact,
          icon: Icon(icon, size: 18, color: onTap == null ? c.lineSoft : c.orange),
          onPressed: onTap,
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(color: c.card, border: Border.all(color: c.line, width: 1.5), borderRadius: BorderRadius.circular(15)),
      child: Row(
        children: [
          arrow(LucideIcons.chevronLeft, 'Bulan sebelumnya', () => setState(() => _from = _from.plus(-1))),
          Expanded(
            child: Text(
              _monthLabel(_from),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: c.ink),
            ),
          ),
          // Cicilan bisa dijadwalkan sampai setahun ke depan.
          arrow(LucideIcons.chevronRight, 'Bulan berikutnya', _from.isBefore(now.plus(12)) ? () => setState(() => _from = _from.plus(1)) : null),
        ],
      ),
    );
  }

  String _boundSummary(Month now) {
    final amount = parseRupiah(_amount.text) ?? 0;
    final tenor = _tenorValue;
    if (tenor == null) return 'Tanpa tenor: dihitung tiap bulan sampai ditandai lunas.';
    final last = _from.plus(tenor - 1);
    final total = 'Total ${formatRupiah(amount * tenor)}';
    if (last.isBefore(now)) return '$total · sudah lunas ${_monthLabel(last)}';
    return '$total · cicilan terakhir ${_monthLabel(last)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final now = context.watch<FinanceProvider>().currentMonth;
    final fieldStyle = TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.ink);
    return SheetScaffold(
      children: [
        SheetTitle(
          _isNew ? 'Tambah cicilan' : (_bound ? 'Edit cicilan' : 'Edit utang'),
          subtitle: _bound
              ? 'Nominal tetap tiap bulan, dihitung otomatis sebagai pengeluaran tetap sampai tenornya selesai'
              : 'Tanpa jadwal dan tanpa nominal minimal. Tiap pembayaran dicatat sebagai pengeluaran bulan itu',
        ),
        if (_isNew) ...[
          const SizedBox(height: 14),
          SegmentedSwitch(labels: const ['Terikat', 'Tidak terikat'], index: _bound ? 0 : 1, onChanged: (i) => setState(() => _bound = i == 0)),
        ],
        const SizedBox(height: 14),
        TextField(
          controller: _title,
          autofocus: _isNew,
          onChanged: (_) => setState(() {}),
          decoration: sheetInputDecoration(c, _bound ? 'Nama, mis. Cicilan motor' : 'Nama, mis. Utang ke Budi'),
          style: fieldStyle,
        ),
        const SizedBox(height: 16),
        if (_bound) ...[
          const SheetLabel('NOMINAL PER BULAN'),
          _RupiahField(controller: _amount, onChanged: (_) => setState(() {})),
          const SizedBox(height: 16),
          const SheetLabel('TENOR'),
          Row(
            children: [
              for (final n in _tenorPresets) ...[
                Expanded(
                  child: SheetChip(
                    compact: true,
                    label: '$n bln',
                    selected: _tenorValue == n,
                    onTap: () => setState(() => _tenor.text = '$n'),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              SizedBox(
                width: 92,
                child: TextField(
                  controller: _tenor,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                  onChanged: (_) => setState(() {}),
                  textAlign: TextAlign.center,
                  decoration: sheetInputDecoration(c, 'Bulan').copyWith(isDense: true),
                  style: fieldStyle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text('Kosongkan bila tenornya belum tahu.', style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w600, color: c.inkMuted2)),
          const SizedBox(height: 16),
          const SheetLabel('MULAI'),
          _monthStepper(c, now),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            decoration: BoxDecoration(color: c.yellowBg, border: Border.all(color: c.yellowBorder), borderRadius: BorderRadius.circular(12)),
            child: Text(_boundSummary(now), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.yellowInk)),
          ),
          const SizedBox(height: 16),
          const SheetLabel('JATUH TEMPO'),
          _DueDayField(value: _dueDay, onChanged: (d) => setState(() => _dueDay = d)),
          if (_paid != null) ...[
            const SizedBox(height: 16),
            _PaidSection(month: now, paid: _paid!.paid, onToggle: () => setState(() => _paid!.paid = !_paid!.paid), proof: _paid!.proof),
          ],
        ] else ...[
          const SheetLabel('TOTAL UTANG'),
          _RupiahField(controller: _total, onChanged: (_) => setState(() {})),
        ],
        const SizedBox(height: 20),
        SheetPrimaryButton(
          label: 'Simpan',
          disabledLabel: (_paid != null && _paid!.paid ? _proofHint(_paid!.proof) : null) ?? (_bound ? 'Isi nama dan nominalnya' : 'Isi nama dan totalnya'),
          onTap: _valid ? _save : null,
        ),
        if (widget.installment != null) ...[
          const SizedBox(height: 10),
          SheetSecondaryButton(label: 'Lunasi & akhiri bulan ini', onTap: _markPaid),
        ],
        if (!_isNew) ...[
          const SizedBox(height: 10),
          SheetSecondaryButton(label: _bound ? 'Hapus cicilan' : 'Hapus utang', destructive: true, onTap: _delete),
        ],
      ],
    );
  }
}

/// Mencatat pembayaran utang tidak terikat, beserta riwayatnya.
Future<void> showDebtSheet(BuildContext context, {required Debt debt}) => _show(context, _DebtSheet(debt: debt));

class _DebtSheet extends StatefulWidget {
  final Debt debt;
  const _DebtSheet({required this.debt});

  @override
  State<_DebtSheet> createState() => _DebtSheetState();
}

class _DebtSheetState extends State<_DebtSheet> {
  final _amount = TextEditingController();
  late DateTime _date;
  late final _proof = ProofController()..addListener(_refresh);

  void _refresh() => setState(() {});

  @override
  void initState() {
    super.initState();
    _date = context.read<FinanceProvider>().today;
  }

  @override
  void dispose() {
    _amount.dispose();
    _proof.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pay() async {
    await context.read<FinanceProvider>().payDebt(widget.debt, parseRupiah(_amount.text)!, date: _date, proof: _proof.newBytes);
    if (mounted) Navigator.of(context).pop();
  }

  void _edit() {
    final nav = Navigator.of(context);
    final parent = nav.context;
    nav.pop();
    showInstallmentSheet(parent, debt: widget.debt);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final finance = context.watch<FinanceProvider>();
    final debt = finance.debts.where((d) => d.id == widget.debt.id).firstOrNull ?? widget.debt;
    final paid = finance.paidOf(debt);
    final left = debt.total - paid;
    final payments = finance.paymentsOf(debt);
    final amount = parseRupiah(_amount.text) ?? 0;
    return SheetScaffold(
      children: [
        SheetTitle(debt.title, subtitle: 'Terbayar ${formatRupiah(paid)} dari ${formatRupiah(debt.total)}'),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: debt.total <= 0 ? 1 : (paid / debt.total).clamp(0.0, 1.0),
            minHeight: 7,
            color: left <= 0 ? c.successInkOr(c.yellowInk2) : c.progressOr(c.orange),
            backgroundColor: c.progressTrack,
          ),
        ),
        const SizedBox(height: 16),
        if (left > 0) ...[
          const SheetLabel('CATAT PEMBAYARAN'),
          _RupiahField(controller: _amount, autofocus: true, onChanged: (_) => setState(() {})),
          const SizedBox(height: 9),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SheetChip(
                label: 'Lunasi ${formatRupiah(left)}',
                selected: amount == left,
                onTap: () => setState(() => _amount.text = formatNumber(left)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SheetFieldBox(label: 'Tanggal', value: DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(_date), onTap: _pickDate),
          const SizedBox(height: 12),
          ProofField(controller: _proof),
          const SizedBox(height: 16),
          SheetPrimaryButton(
            label: 'Bayar',
            disabledLabel: amount > 0 ? (_proofHint(_proof) ?? '') : 'Isi jumlah pembayaran',
            onTap: amount > 0 && _proof.ready ? _pay : null,
          ),
        ] else
          Text('Utang ini sudah lunas.', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.yellowInk2)),
        if (payments.isNotEmpty) ...[
          const SizedBox(height: 18),
          const SheetLabel('RIWAYAT PEMBAYARAN'),
          for (final p in payments)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(DateFormat('d MMMM yyyy', 'id_ID').format(p.date), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.inkMuted3)),
                  ),
                  if (p.proof != null) ProofBadge(name: p.proof!),
                  Text(formatRupiah(p.amount), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: c.ink)),
                ],
              ),
            ),
        ],
        const SizedBox(height: 10),
        SheetSecondaryButton(label: 'Edit nama dan total', onTap: _edit),
      ],
    );
  }
}

/// Mengisi satu angka rupiah: gaji bulanan atau saldo tabungan.
Future<void> showAmountSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required double? initial,
  required Future<void> Function(double) onSave,
}) =>
    _show(context, _AmountSheet(title: title, subtitle: subtitle, initial: initial, onSave: onSave));

class _AmountSheet extends StatefulWidget {
  final String title;
  final String subtitle;
  final double? initial;
  final Future<void> Function(double) onSave;
  const _AmountSheet({required this.title, required this.subtitle, required this.initial, required this.onSave});

  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
  late final _amount = TextEditingController(text: _initial(widget.initial));

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SheetScaffold(
      children: [
        SheetTitle(widget.title, subtitle: widget.subtitle),
        const SizedBox(height: 14),
        _RupiahField(controller: _amount, autofocus: true, onChanged: (_) => setState(() {})),
        const SizedBox(height: 20),
        SheetPrimaryButton(
          label: 'Simpan',
          disabledLabel: 'Isi jumlahnya',
          onTap: parseRupiah(_amount.text) == null
              ? null
              : () async {
                  await widget.onSave(parseRupiah(_amount.text)!);
                  if (context.mounted) Navigator.of(context).pop();
                },
        ),
      ],
    );
  }
}
