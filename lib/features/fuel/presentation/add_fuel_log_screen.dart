import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/form_fields.dart';

class AddFuelLogScreen extends ConsumerStatefulWidget {
  final Vehicle vehicle;

  /// Bila diisi, layar berfungsi sebagai form ubah.
  final FuelLog? existing;
  const AddFuelLogScreen({super.key, required this.vehicle, this.existing});

  @override
  ConsumerState<AddFuelLogScreen> createState() => _AddFuelLogScreenState();
}

class _AddFuelLogScreenState extends ConsumerState<AddFuelLogScreen> {
  final _form = GlobalKey<FormState>();
  FuelLog? get _ex => widget.existing;
  late final _odo = TextEditingController(
    text: (_ex?.odometer ?? widget.vehicle.currentOdometer).toString(),
  );
  late final _liters = TextEditingController(
    text: _ex == null
        ? null
        : formatDecimal(_ex!.liters).replaceAll(RegExp(r',?0+$'), ''),
  );
  late final _price = TextEditingController(
    text: _ex?.pricePerLiter.toString(),
  );
  late final _total = TextEditingController(text: _ex?.totalCost.toString());
  late final _fuelType = TextEditingController(text: _ex?.fuelType);
  late final _notes = TextEditingController(text: _ex?.notes);
  late DateTime _date = _ex?.refuelDate ?? DateTime.now();
  late bool _full = _ex?.isFullTank ?? true;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_odo, _liters, _price, _total, _fuelType, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  int? get _computedTotal {
    final l = parseDouble(_liters.text);
    final p = parseInt(_price.text);
    if (l == null || p == null) return null;
    return (l * p).round();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(fuelRepositoryProvider);
      final fuelType = _fuelType.text.trim().isEmpty
          ? null
          : _fuelType.text.trim();
      final notes = _notes.text.trim().isEmpty ? null : _notes.text.trim();
      if (_ex == null) {
        await repo.add(
          vehicleId: widget.vehicle.id,
          refuelDate: _date,
          odometer: parseInt(_odo.text) ?? 0,
          liters: parseDouble(_liters.text)!,
          pricePerLiter: parseInt(_price.text)!,
          totalCost: parseInt(_total.text),
          fuelType: fuelType,
          isFullTank: _full,
          notes: notes,
        );
      } else {
        await repo.update(
          id: _ex!.id,
          vehicleId: widget.vehicle.id,
          refuelDate: _date,
          odometer: parseInt(_odo.text) ?? 0,
          liters: parseDouble(_liters.text)!,
          pricePerLiter: parseInt(_price.text)!,
          totalCost: parseInt(_total.text),
          fuelType: fuelType,
          isFullTank: _full,
          notes: notes,
        );
      }
      if (mounted) {
        Navigator.pop(context);
        showSnack(
          context,
          _ex == null ? 'Pengisian BBM tersimpan' : 'Catatan BBM diperbarui',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final computed = _computedTotal;
    return Scaffold(
      appBar: AppBar(title: Text(_ex == null ? 'Catat BBM' : 'Ubah BBM')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              widget.vehicle.name,
              style: const TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 12),
            DateField(
              label: 'Tanggal pengisian',
              value: _date,
              onChanged: (d) => setState(() => _date = d),
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _odo,
              label: 'Odometer',
              numeric: true,
              suffix: 'km',
              required: true,
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _liters,
              label: 'Jumlah liter',
              numeric: true,
              decimal: true,
              suffix: 'L',
              required: true,
              onChanged: (_) => setState(() {}),
              extraValidator: (v) {
                final d = parseDouble(v);
                return d == null || d <= 0 ? 'Harus lebih dari 0' : null;
              },
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _price,
              label: 'Harga per liter',
              numeric: true,
              prefix: 'Rp',
              required: true,
              onChanged: (_) => setState(() {}),
              extraValidator: (v) {
                final d = parseInt(v);
                return d == null || d <= 0 ? 'Harus lebih dari 0' : null;
              },
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _total,
              label: 'Total bayar (opsional)',
              numeric: true,
              prefix: 'Rp',
            ),
            if (computed != null && _total.text.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text(
                  'Dihitung otomatis: ${formatRupiah(computed)}',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _fuelType,
              label: 'Jenis BBM (mis. Pertamax)',
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Isi penuh (full tank)'),
              subtitle: const Text(
                'Dibutuhkan untuk menghitung konsumsi km/L',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              value: _full,
              onChanged: (v) => setState(() => _full = v),
            ),
            const SizedBox(height: 8),
            AppTextField(controller: _notes, label: 'Catatan', maxLines: 2),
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
