import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/receipt_storage.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/form_fields.dart';

class AddServiceLogScreen extends ConsumerStatefulWidget {
  final Vehicle vehicle;
  final Reminder? linkedReminder;

  /// Bila diisi, layar berfungsi sebagai form ubah.
  final ServiceLog? existing;
  const AddServiceLogScreen({
    super.key,
    required this.vehicle,
    this.linkedReminder,
    this.existing,
  });

  @override
  ConsumerState<AddServiceLogScreen> createState() =>
      _AddServiceLogScreenState();
}

class _AddServiceLogScreenState extends ConsumerState<AddServiceLogScreen> {
  final _form = GlobalKey<FormState>();
  ServiceLog? get _ex => widget.existing;
  late final _title = TextEditingController(
    text: _ex?.title ?? widget.linkedReminder?.title,
  );
  late final _odo = TextEditingController(
    text: (_ex?.odometer ?? widget.vehicle.currentOdometer).toString(),
  );
  late final _cost = TextEditingController(text: _ex?.totalCost.toString());
  late final _workshop = TextEditingController(text: _ex?.workshopName);
  late final _notes = TextEditingController(text: _ex?.notes);
  late DateTime _date = _ex?.serviceDate ?? DateTime.now();
  late String _category = _ex?.category ?? ServiceCategory.routineService;
  int? _reminderId;
  String? _pickedImagePath;
  bool _removeReceipt = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _reminderId = widget.linkedReminder?.id;
  }

  @override
  void dispose() {
    for (final c in [_title, _odo, _cost, _workshop, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final x = await ImagePicker().pickImage(source: source);
    if (x != null) setState(() => _pickedImagePath = x.path);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    String? receipt;
    try {
      if (_pickedImagePath != null) {
        receipt = await ReceiptStorage.saveCompressed(_pickedImagePath!);
      }
      String? nn(TextEditingController c) =>
          c.text.trim().isEmpty ? null : c.text.trim();
      final repo = ref.read(serviceRepositoryProvider);
      if (_ex == null) {
        await repo.recordService(
          vehicleId: widget.vehicle.id,
          category: _category,
          title: _title.text.trim(),
          serviceDate: _date,
          odometer: parseInt(_odo.text) ?? 0,
          totalCost: parseInt(_cost.text) ?? 0,
          workshopName: nn(_workshop),
          receiptImagePath: receipt,
          notes: nn(_notes),
          linkedReminderId: _reminderId,
        );
      } else {
        await repo.update(
          log: _ex!,
          category: _category,
          title: _title.text.trim(),
          serviceDate: _date,
          odometer: parseInt(_odo.text) ?? 0,
          totalCost: parseInt(_cost.text) ?? 0,
          workshopName: nn(_workshop),
          notes: nn(_notes),
          newReceipt: receipt,
          removeReceipt: _removeReceipt,
        );
      }
      if (mounted) {
        Navigator.pop(context);
        showSnack(
          context,
          _ex == null ? 'Servis tersimpan' : 'Servis diperbarui',
        );
      }
    } catch (e) {
      if (receipt != null) await ReceiptStorage.delete(receipt);
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, 'Gagal menyimpan: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reminders =
        (ref.watch(remindersProvider(widget.vehicle.id)).value ?? const [])
            .where((r) => !r.isCompleted || r.id == _reminderId)
            .toList();

    return Scaffold(
      appBar: AppBar(title: Text(_ex == null ? 'Catat Servis' : 'Ubah Servis')),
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
            AppTextField(
              controller: _title,
              label: 'Judul (mis. Ganti oli)',
              required: true,
              maxLength: 150,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _category,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: [
                for (final c in ServiceCategory.all)
                  DropdownMenuItem(
                    value: c,
                    child: Text(ServiceCategory.label(c)),
                  ),
              ],
              onChanged: (v) => setState(() => _category = v!),
            ),
            const SizedBox(height: 14),
            DateField(
              label: 'Tanggal servis',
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
              controller: _cost,
              label: 'Total biaya',
              numeric: true,
              prefix: 'Rp',
              required: true,
            ),
            const SizedBox(height: 14),
            AppTextField(controller: _workshop, label: 'Nama bengkel'),
            const SizedBox(height: 14),
            if (_ex == null && reminders.isNotEmpty) ...[
              DropdownButtonFormField<int?>(
                initialValue: _reminderId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Selesaikan pengingat (opsional)',
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Tidak ada'),
                  ),
                  for (final r in reminders)
                    DropdownMenuItem<int?>(value: r.id, child: Text(r.title)),
                ],
                onChanged: (v) => setState(() => _reminderId = v),
              ),
              const SizedBox(height: 14),
            ],
            AppTextField(controller: _notes, label: 'Catatan', maxLines: 3),
            const SizedBox(height: 14),
            _ReceiptPicker(
              path: _pickedImagePath,
              existingName: _removeReceipt ? null : _ex?.receiptImagePath,
              onRemoveExisting: () => setState(() => _removeReceipt = true),
              onCamera: () => _pickImage(ImageSource.camera),
              onGallery: () => _pickImage(ImageSource.gallery),
              onClear: () => setState(() => _pickedImagePath = null),
            ),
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

class _ReceiptPicker extends StatelessWidget {
  final String? path;
  final String? existingName;
  final VoidCallback onRemoveExisting;
  final VoidCallback onCamera, onGallery, onClear;
  const _ReceiptPicker({
    required this.path,
    required this.existingName,
    required this.onRemoveExisting,
    required this.onCamera,
    required this.onGallery,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Foto struk (opsional)',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          if (path != null)
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    File(path!),
                    height: 160,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned(
                  right: 6,
                  top: 6,
                  child: IconSquareButton(icon: Icons.close, onTap: onClear),
                ),
              ],
            )
          else ...[
            if (existingName != null) ...[
              FutureBuilder<File>(
                future: ReceiptStorage.resolve(existingName!),
                builder: (_, snap) => snap.hasData && snap.data!.existsSync()
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(
                          snap.data!,
                          height: 140,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      )
                    : const Text(
                        'Foto tersimpan (tidak ditemukan)',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
              ),
              TextButton.icon(
                onPressed: onRemoveExisting,
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Hapus foto'),
              ),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onCamera,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Kamera'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onGallery,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Galeri'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
