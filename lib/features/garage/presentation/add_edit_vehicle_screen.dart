import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/form_fields.dart';

class AddEditVehicleScreen extends ConsumerStatefulWidget {
  final Vehicle? vehicle;
  const AddEditVehicleScreen({super.key, this.vehicle});

  @override
  ConsumerState<AddEditVehicleScreen> createState() =>
      _AddEditVehicleScreenState();
}

class _AddEditVehicleScreenState extends ConsumerState<AddEditVehicleScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.vehicle?.name);
  late final _plate = TextEditingController(text: widget.vehicle?.plateNumber);
  late final _brand = TextEditingController(text: widget.vehicle?.brandModel);
  late final _year =
      TextEditingController(text: widget.vehicle?.year?.toString());
  late final _odo = TextEditingController(
      text: (widget.vehicle?.currentOdometer ?? 0).toString());
  late String _type = widget.vehicle?.type ?? VehicleType.car;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _plate, _brand, _year, _odo]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final repo = ref.read(vehicleRepositoryProvider);
    String? nn(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    try {
      if (widget.vehicle == null) {
        await repo.add(VehiclesCompanion.insert(
          name: _name.text.trim(),
          type: _type,
          plateNumber: Value(nn(_plate)),
          brandModel: Value(nn(_brand)),
          year: Value(parseInt(_year.text)),
          currentOdometer: Value(parseInt(_odo.text) ?? 0),
        ));
      } else {
        await repo.update(
          widget.vehicle!.id,
          VehiclesCompanion(
            name: Value(_name.text.trim()),
            type: Value(_type),
            plateNumber: Value(nn(_plate)),
            brandModel: Value(nn(_brand)),
            year: Value(parseInt(_year.text)),
            currentOdometer: Value(parseInt(_odo.text) ?? 0),
          ),
        );
        // Kenaikan odometer lewat form ubah ikut tercatat untuk tracking jarak.
        final newOdo = parseInt(_odo.text) ?? 0;
        if (newOdo > widget.vehicle!.currentOdometer) {
          await repo.recordOdometer(widget.vehicle!.id, newOdo);
        }
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, 'Gagal menyimpan: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.vehicle != null;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Ubah Kendaraan' : 'Tambah Kendaraan')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            PillSegments<String>(
              options: [
                for (final t in VehicleType.all) (t, VehicleType.label(t)),
              ],
              value: _type,
              onChanged: (v) => setState(() => _type = v),
            ),
            const SizedBox(height: 16),
            AppTextField(
                controller: _name,
                label: 'Nama kendaraan',
                required: true,
                maxLength: 100),
            const SizedBox(height: 14),
            AppTextField(controller: _plate, label: 'Nomor polisi'),
            const SizedBox(height: 14),
            AppTextField(controller: _brand, label: 'Merek / model'),
            const SizedBox(height: 14),
            AppTextField(
              controller: _year,
              label: 'Tahun',
              numeric: true,
              extraValidator: (v) {
                final y = parseInt(v);
                if (y != null && (y < 1950 || y > DateTime.now().year + 1)) {
                  return 'Tahun tidak valid';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            AppTextField(
                controller: _odo,
                label: 'Odometer saat ini',
                numeric: true,
                suffix: 'km',
                required: true),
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
