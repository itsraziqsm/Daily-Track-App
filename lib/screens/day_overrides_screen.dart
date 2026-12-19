import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/day_override.dart';
import '../providers/schedule_provider.dart';
import '../theme/app_theme.dart';
import '../utils/app_time.dart';
import '../widgets/finance_rows.dart';
import '../widgets/section_parts.dart';
import '../widgets/segmented_switch.dart';
import '../widgets/sheet_parts.dart';

/// Rentang tanggal berurutan yang berbagi pengecualian yang sama.
class DayOverrideRange {
  final DateTime from;
  final DateTime to;
  final DayOverride sample;
  final List<String> dates;

  const DayOverrideRange(this.from, this.to, this.sample, this.dates);

  int get days => dates.length;
}

/// Menggabungkan pengecualian per tanggal menjadi rentang: tanggal yang
/// berurutan dengan jenis, template, dan keterangan sama jadi satu.
List<DayOverrideRange> groupOverrides(List<DayOverride> overrides) {
  final sorted = [...overrides]..sort((a, b) => a.date.compareTo(b.date));
  final out = <DayOverrideRange>[];
  for (final o in sorted) {
    final d = DateTime.parse(o.date);
    final last = out.isEmpty ? null : out.last;
    final next = last == null ? null : DateTime(last.to.year, last.to.month, last.to.day + 1);
    if (last != null &&
        next == d &&
        last.sample.kind == o.kind &&
        last.sample.templateId == o.templateId &&
        last.sample.note == o.note) {
      out[out.length - 1] = DayOverrideRange(last.from, d, last.sample, [...last.dates, o.date]);
    } else {
      out.add(DayOverrideRange(d, d, o, [o.date]));
    }
  }
  return out;
}

String _rangeLabel(DateTime from, DateTime to) {
  final f = DateFormat('EEE, d MMM', 'id_ID');
  if (from == to) return DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(from);
  return '${f.format(from)} – ${f.format(to)}';
}

/// Daftar hari libur dan tanggal bertemplate khusus, dibuka dari Pengaturan.
class DayOverridesScreen extends StatelessWidget {
  const DayOverridesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final provider = context.watch<ScheduleProvider>();
    final today = AppTime.dateKey(AppTime.now());
    final ranges = groupOverrides(provider.dayOverrides);
    final upcoming = ranges.where((r) => AppTime.dateKey(r.to).compareTo(today) >= 0).toList();
    final past = ranges.where((r) => AppTime.dateKey(r.to).compareTo(today) < 0).toList().reversed.toList();

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        title: Text(
          'Hari libur',
          style: TextStyle(fontFamily: AppFonts.title, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: c.ink),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 4, 22, 30),
        children: [
          Text(
            'Hari libur tidak dihitung: streak tidak putus dan statistik tidak turun. '
            'Bisa juga memakai template lain khusus tanggal tertentu.',
            style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 12, fontWeight: FontWeight.w600, color: c.inkMuted, height: 1.4),
          ),
          const SizedBox(height: 18),
          const SectionLabel('HARI INI & KE DEPAN'),
          if (upcoming.isEmpty) const SectionHint('Belum ada hari libur yang direncanakan.'),
          for (final r in upcoming) _RangeRow(range: r),
          FinanceAddRow(label: 'Tambah hari libur', onTap: () => showDayOverrideSheet(context)),
          if (past.isNotEmpty) ...[
            const SizedBox(height: 24),
            const SectionLabel('SUDAH LEWAT'),
            for (final r in past.take(20)) _RangeRow(range: r, past: true),
          ],
        ],
      ),
    );
  }
}

class _RangeRow extends StatelessWidget {
  final DayOverrideRange range;
  final bool past;
  const _RangeRow({required this.range, this.past = false});

  Future<void> _delete(BuildContext context, String title) async {
    final provider = context.read<ScheduleProvider>();
    final choice = await showConfirmDialog(
      context,
      title: 'Hapus pengecualian ini?',
      message: '$title (${_rangeLabel(range.from, range.to)}) kembali memakai jadwal biasa.',
      actions: const {'delete': 'Hapus'},
    );
    if (choice != null) await provider.clearDayOverrides(range.dates);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final provider = context.watch<ScheduleProvider>();
    final o = range.sample;
    final template = o.isOff ? null : provider.templates.where((t) => t.id == o.templateId).firstOrNull;
    final title = o.isOff ? (o.note ?? 'Libur') : (template?.name ?? 'Template terhapus');
    final sub = [
      _rangeLabel(range.from, range.to),
      if (range.days > 1) '${range.days} hari',
      if (!o.isOff && o.note != null) o.note!,
    ].join(' · ');
    return Opacity(
      opacity: past ? 0.6 : 1,
      child: GestureDetector(
        onTap: () => _delete(context, title),
        behavior: HitTestBehavior.opaque,
        child: Container(
          margin: const EdgeInsets.only(bottom: 7),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: o.isOff ? c.cardWarm : c.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: o.isOff ? c.yellowBorder2 : c.lineSoft2),
          ),
          child: Row(
            children: [
              Icon(o.isOff ? LucideIcons.palmtree : LucideIcons.layoutTemplate, size: 18, color: o.isOff ? c.yellowInk2 : c.inkMuted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: c.ink)),
                    const SizedBox(height: 2),
                    Text(sub, style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w600, color: c.inkMuted)),
                  ],
                ),
              ),
              Icon(LucideIcons.x, size: 16, color: c.inkMuted2),
            ],
          ),
        ),
      ),
    );
  }
}

/// Menambah hari libur atau template khusus untuk satu tanggal/rentang.
Future<void> showDayOverrideSheet(BuildContext context, {DateTime? from}) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _DayOverrideSheet(from: from),
    );

class _DayOverrideSheet extends StatefulWidget {
  final DateTime? from;
  const _DayOverrideSheet({this.from});

  @override
  State<_DayOverrideSheet> createState() => _DayOverrideSheetState();
}

class _DayOverrideSheetState extends State<_DayOverrideSheet> {
  static const _presets = ['Sakit', 'Cuti', 'Mudik', 'Libur nasional'];

  late DateTime _from;
  late DateTime _to;
  bool _off = true;
  int? _templateId;
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    final now = AppTime.now();
    final start = widget.from ?? DateTime(now.year, now.month, now.day);
    _from = start;
    _to = start;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  int get _days => DateTime.utc(_to.year, _to.month, _to.day).difference(DateTime.utc(_from.year, _from.month, _from.day)).inDays + 1;

  bool get _valid => _days >= 1 && _days <= ScheduleProvider.maxOverrideDays && (_off || _templateId != null);

  Future<void> _pick(bool start) async {
    final now = AppTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? _from : _to,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2, 12, 31),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _from = picked;
        if (_to.isBefore(_from)) _to = _from;
      } else {
        _to = picked;
        if (_to.isBefore(_from)) _from = _to;
      }
    });
  }

  Future<void> _save() async {
    await context.read<ScheduleProvider>().setDayOverride(
          from: _from,
          to: _to,
          kind: _off ? DayOverrideKind.off : DayOverrideKind.template,
          templateId: _templateId,
          note: _note.text,
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final provider = context.watch<ScheduleProvider>();
    final f = DateFormat('EEE, d MMM yyyy', 'id_ID');
    final overlap = [
      for (var i = 0; i < _days && i < ScheduleProvider.maxOverrideDays; i++)
        if (provider.overrideFor(DateTime(_from.year, _from.month, _from.day + i)) != null) i,
    ].length;
    final note = _note.text.trim();

    return SheetScaffold(
      children: [
        const SheetTitle('Tambah pengecualian', subtitle: 'Libur, atau pakai template lain khusus tanggal ini'),
        const SizedBox(height: 14),
        SegmentedSwitch(labels: const ['Libur', 'Template lain'], index: _off ? 0 : 1, onChanged: (i) => setState(() => _off = i == 0)),
        const SizedBox(height: 16),
        const SheetLabel('TANGGAL'),
        Row(
          children: [
            Expanded(child: SheetFieldBox(label: 'Mulai', value: f.format(_from), onTap: () => _pick(true))),
            const SizedBox(width: 8),
            Expanded(child: SheetFieldBox(label: 'Sampai', value: f.format(_to), onTap: () => _pick(false))),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          _days > ScheduleProvider.maxOverrideDays
              ? 'Paling banyak ${ScheduleProvider.maxOverrideDays} hari sekali simpan.'
              : '$_days hari${overlap > 0 ? ' · $overlap tanggal sudah punya pengecualian dan akan ditimpa' : ''}',
          style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w600, color: overlap > 0 || _days > ScheduleProvider.maxOverrideDays ? c.warningInk : c.inkMuted2),
        ),
        const SizedBox(height: 16),
        if (!_off) ...[
          const SheetLabel('TEMPLATE'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in provider.templates) SheetChip(label: t.name, selected: _templateId == t.id, onTap: () => setState(() => _templateId = t.id)),
            ],
          ),
          const SizedBox(height: 16),
        ],
        const SheetLabel('KETERANGAN'),
        if (_off) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in _presets) SheetChip(label: p, selected: note == p, onTap: () => setState(() => _note.text = p)),
            ],
          ),
          const SizedBox(height: 9),
        ],
        TextField(
          controller: _note,
          onChanged: (_) => setState(() {}),
          decoration: sheetInputDecoration(c, _off ? 'Mis. Mudik lebaran (opsional)' : 'Mis. Ujian akhir (opsional)'),
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.ink),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          decoration: BoxDecoration(color: c.yellowBg, border: Border.all(color: c.yellowBorder), borderRadius: BorderRadius.circular(12)),
          child: Text(
            _off
                ? 'Kegiatan tidak dihitung, pengingatnya tidak berbunyi, streak tidak putus, dan statistik tidak turun.'
                : 'Hari Ini dan pengingat memakai template ini, bukan template harinya.',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.yellowInk),
          ),
        ),
        const SizedBox(height: 20),
        SheetPrimaryButton(
          label: 'Simpan',
          disabledLabel: _off || _templateId != null ? 'Rentang terlalu panjang' : 'Pilih templatenya',
          onTap: _valid ? _save : null,
        ),
      ],
    );
  }
}
