import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/form_fields.dart';
import '../../../shared/widgets/wizard.dart';
import '../data/reminder_repository.dart';

class AddReminderScreen extends ConsumerStatefulWidget {
  final Vehicle vehicle;
  const AddReminderScreen({super.key, required this.vehicle});

  @override
  ConsumerState<AddReminderScreen> createState() => _AddReminderScreenState();
}

class _AddReminderScreenState extends ConsumerState<AddReminderScreen> {
  final _title = TextEditingController();
  final _intervalKm = TextEditingController();
  final _period = TextEditingController();
  final _targetKm = TextEditingController();
  bool _recurring = true;
  String _trigger = TriggerType.odometer;
  DateTime? _targetDate;
  bool _periodInYears = false;
  DateTime _startDate = DateTime.now();

  int get _periodMonths =>
      (parseInt(_period.text) ?? 0) * (_periodInYears ? 12 : 1);
  bool _saving = false;

  bool get _needsKm => _trigger != TriggerType.date;
  bool get _needsDays => _trigger != TriggerType.odometer;

  @override
  void dispose() {
    for (final c in [_title, _intervalKm, _period, _targetKm]) {
      c.dispose();
    }
    super.dispose();
  }

  static const _steps = [
    (Icons.notifications_active_outlined, 'Jenis'),
    (Icons.tune, 'Pemicu'),
    (Icons.task_alt_outlined, 'Konfirmasi'),
  ];
  final _stepKeys = List.generate(2, (_) => GlobalKey<FormState>());
  int _step = 0;

  void _next() {
    if (_step < 2 && !_stepKeys[_step].currentState!.validate()) return;
    if (_step == 1 && !_recurring && _needsDays && _targetDate == null) {
      showSnack(context, 'Pilih tanggal target');
      return;
    }
    if (_step == 2) {
      _save();
    } else {
      setState(() => _step++);
    }
  }

  void _back() {
    if (_step == 0) {
      Navigator.pop(context);
    } else {
      setState(() => _step--);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(reminderRepositoryProvider)
          .create(
            vehicleId: widget.vehicle.id,
            title: _title.text.trim(),
            triggerType: _trigger,
            recurring: _recurring,
            intervalKm: parseInt(_intervalKm.text),
            intervalMonths: _recurring && _needsDays ? _periodMonths : null,
            lastDoneDate: _recurring && _needsDays ? _startDate : null,
            targetOdometer: parseInt(_targetKm.text),
            targetDate: _targetDate,
          );
      if (mounted) {
        Navigator.pop(context);
        showSnack(context, 'Pengingat dibuat');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, e.toString());
      }
    }
  }

  String? _positive(String? v) {
    final n = parseInt(v);
    return n == null || n <= 0 ? 'Harus lebih dari 0' : null;
  }

  String get _detail {
    final parts = <String>[];
    if (_recurring) {
      if (_needsKm) {
        parts.add('Setiap ${formatKm(parseInt(_intervalKm.text) ?? 0)}');
      }
      if (_needsDays) {
        parts.add('Setiap ${formatPeriod(_periodMonths)}');
        parts.add(
          'Berikutnya ${formatDate(ReminderRepository.addMonths(_startDate, _periodMonths))}',
        );
      }
    } else {
      if (_needsKm) {
        parts.add('Pada ${formatKm(parseInt(_targetKm.text) ?? 0)}');
      }
      if (_needsDays && _targetDate != null) {
        parts.add('Pada ${formatDate(_targetDate!)}');
      }
    }
    return parts.join('\n');
  }

  Widget _stepBody() {
    switch (_step) {
      case 0:
        return Form(
          key: _stepKeys[0],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Jenis pengingat',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              SelectCard(
                icon: Icons.repeat,
                title: 'Berulang',
                subtitle: 'Bergeser otomatis tiap servis ditautkan (mis. oli tiap 5.000 km)',
                selected: _recurring,
                onTap: () => setState(() => _recurring = true),
              ),
              const SizedBox(height: 10),
              SelectCard(
                icon: Icons.looks_one_outlined,
                title: 'Sekali pakai',
                subtitle:
                    'Satu kali pada target tertentu (mis. perpanjang STNK)',
                selected: !_recurring,
                onTap: () => setState(() => _recurring = false),
              ),
              const SizedBox(height: 18),
              AppTextField(
                controller: _title,
                label: 'Nama pengingat (mis. Ganti oli)',
                required: true,
                maxLength: 150,
              ),
            ],
          ),
        );
      case 1:
        return Form(
          key: _stepKeys[1],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Dipicu oleh',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              for (final t in TriggerType.all) ...[
                SelectCard(
                  icon: switch (t) {
                    TriggerType.odometer => Icons.speed,
                    TriggerType.date => Icons.event_outlined,
                    _ => Icons.alt_route,
                  },
                  title: TriggerType.label(t),
                  selected: _trigger == t,
                  onTap: () => setState(() => _trigger = t),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 8),
              if (_recurring) ...[
                if (_needsKm) ...[
                  AppTextField(
                    controller: _intervalKm,
                    label: 'Setiap berapa km',
                    numeric: true,
                    suffix: 'km',
                    required: true,
                    extraValidator: _positive,
                  ),
                  const SizedBox(height: 14),
                ],
                if (_needsDays) ...[
                  const Text(
                    'Periode pengulangan',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  PillSegments<bool>(
                    options: const [(false, 'Bulan'), (true, 'Tahun')],
                    value: _periodInYears,
                    onChanged: (v) => setState(() => _periodInYears = v),
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: _period,
                    label: _periodInYears
                        ? 'Setiap berapa tahun'
                        : 'Setiap berapa bulan',
                    numeric: true,
                    suffix: _periodInYears ? 'tahun' : 'bulan',
                    required: true,
                    extraValidator: _positive,
                  ),
                  const SizedBox(height: 14),
                  DateField(
                    label: 'Terakhir dilakukan (tanggal)',
                    value: _startDate,
                    lastDate: DateTime.now(),
                    onChanged: (d) => setState(() => _startDate = d),
                  ),
                ],
              ] else ...[
                if (_needsKm) ...[
                  AppTextField(
                    controller: _targetKm,
                    label: 'Target odometer',
                    numeric: true,
                    suffix: 'km',
                    required: true,
                    extraValidator: _positive,
                  ),
                  const SizedBox(height: 14),
                ],
                if (_needsDays)
                  DateField(
                    label: 'Tanggal target',
                    value: _targetDate,
                    firstDate: DateTime.now().subtract(const Duration(days: 1)),
                    onChanged: (d) => setState(() => _targetDate = d),
                  ),
              ],
            ],
          ),
        );
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Periksa kembali',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 14),
            AppCard(
              child: Column(
                children: [
                  SummaryRow(label: 'Kendaraan', value: widget.vehicle.name),
                  SummaryRow(label: 'Nama', value: _title.text.trim()),
                  SummaryRow(
                    label: 'Jenis',
                    value: _recurring ? 'Berulang' : 'Sekali pakai',
                  ),
                  SummaryRow(
                    label: 'Pemicu',
                    value: TriggerType.label(_trigger),
                  ),
                  SummaryRow(label: 'Jadwal', value: _detail),
                ],
              ),
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.vehicle;
    return WizardScaffold(
      title: 'Tambah Pengingat',
      subtitle: '${v.name} · odometer ${formatKm(v.currentOdometer)}',
      steps: _steps,
      current: _step,
      saving: _saving,
      onBack: _back,
      onNext: _next,
      child: _stepBody(),
    );
  }
}
