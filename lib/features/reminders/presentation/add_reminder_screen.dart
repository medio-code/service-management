import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/form_fields.dart';

class AddReminderScreen extends ConsumerStatefulWidget {
  final Vehicle vehicle;
  const AddReminderScreen({super.key, required this.vehicle});

  @override
  ConsumerState<AddReminderScreen> createState() => _AddReminderScreenState();
}

class _AddReminderScreenState extends ConsumerState<AddReminderScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _intervalKm = TextEditingController();
  final _intervalDays = TextEditingController();
  final _targetKm = TextEditingController();
  bool _recurring = true;
  String _trigger = TriggerType.odometer;
  DateTime? _targetDate;
  bool _saving = false;

  bool get _needsKm => _trigger != TriggerType.date;
  bool get _needsDays => _trigger != TriggerType.odometer;

  @override
  void dispose() {
    for (final c in [_title, _intervalKm, _intervalDays, _targetKm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (!_recurring && _needsDays && _targetDate == null) {
      showSnack(context, 'Pilih tanggal target');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(reminderRepositoryProvider).create(
            vehicleId: widget.vehicle.id,
            title: _title.text.trim(),
            triggerType: _trigger,
            recurring: _recurring,
            intervalKm: parseInt(_intervalKm.text),
            intervalDays: parseInt(_intervalDays.text),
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

  @override
  Widget build(BuildContext context) {
    final v = widget.vehicle;
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah Pengingat')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('${v.name} · odometer ${formatKm(v.currentOdometer)}',
                style: const TextStyle(color: AppColors.textMuted)),
            const SizedBox(height: 12),
            AppTextField(
                controller: _title,
                label: 'Nama pengingat (mis. Ganti oli)',
                required: true,
                maxLength: 150),
            const SizedBox(height: 14),
            const Text('Jenis pengingat',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            PillSegments<bool>(
              options: const [(true, 'Berulang'), (false, 'Sekali pakai')],
              value: _recurring,
              onChanged: (x) => setState(() => _recurring = x),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 4),
              child: Text(
                _recurring
                    ? 'Bergeser otomatis setiap servis ditautkan (mis. oli tiap 5.000 km).'
                    : 'Satu kali saja pada target tertentu (mis. perpanjang STNK).',
                style:
                    const TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
            ),
            const SizedBox(height: 18),
            const Text('Dipicu oleh',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            PillSegments<String>(
              options: [
                for (final t in TriggerType.all) (t, TriggerType.label(t)),
              ],
              value: _trigger,
              onChanged: (x) => setState(() => _trigger = x),
            ),
            const SizedBox(height: 18),
            if (_recurring) ...[
              if (_needsKm) ...[
                AppTextField(
                    controller: _intervalKm,
                    label: 'Setiap berapa km',
                    numeric: true,
                    suffix: 'km',
                    required: true,
                    extraValidator: _positive),
                const SizedBox(height: 14),
              ],
              if (_needsDays)
                AppTextField(
                    controller: _intervalDays,
                    label: 'Setiap berapa hari',
                    numeric: true,
                    suffix: 'hari',
                    required: true,
                    extraValidator: _positive),
            ] else ...[
              if (_needsKm) ...[
                AppTextField(
                    controller: _targetKm,
                    label: 'Target odometer',
                    numeric: true,
                    suffix: 'km',
                    required: true,
                    extraValidator: _positive),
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
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}
