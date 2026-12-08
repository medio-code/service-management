import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/receipt_storage.dart';
import '../../../shared/widgets/common.dart';
import '../../../shared/widgets/form_fields.dart';
import '../../../shared/widgets/wizard.dart';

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

  static const _steps = [
    (Icons.build_outlined, 'Jenis'),
    (Icons.event_outlined, 'Waktu'),
    (Icons.receipt_long_outlined, 'Detail'),
    (Icons.task_alt_outlined, 'Konfirmasi'),
  ];

  static (IconData, String) _catInfo(String c) => switch (c) {
        ServiceCategory.routineService =>
          (Icons.build_outlined, 'Ganti oli, filter, pengecekan berkala'),
        ServiceCategory.repair =>
          (Icons.handyman_outlined, 'Perbaikan kerusakan'),
        ServiceCategory.sparePart =>
          (Icons.inventory_2_outlined, 'Beli atau ganti komponen'),
        ServiceCategory.taxAdmin =>
          (Icons.receipt_long_outlined, 'Pajak, STNK, asuransi'),
        _ => (Icons.more_horiz, 'Biaya lain terkait kendaraan'),
      };

  final _stepKeys = List.generate(3, (_) => GlobalKey<FormState>());
  int _step = 0;

  void _next() {
    // Langkah 0-2 punya form sendiri; langkah terakhir menyimpan.
    if (_step < 3 && !_stepKeys[_step].currentState!.validate()) return;
    if (_step == 3) {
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

  Widget _stepBody(List<Reminder> reminders) {
    switch (_step) {
      case 0:
        return Form(
          key: _stepKeys[0],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Pilih jenis servis',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
              const SizedBox(height: 14),
              for (final c in ServiceCategory.all) ...[
                SelectCard(
                  icon: _catInfo(c).$1,
                  title: ServiceCategory.label(c),
                  subtitle: _catInfo(c).$2,
                  selected: _category == c,
                  onTap: () => setState(() => _category = c),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 8),
              AppTextField(
                controller: _title,
                label: 'Judul (mis. Ganti oli)',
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
              const Text('Kapan servisnya?',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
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
            ],
          ),
        );
      case 2:
        return Form(
          key: _stepKeys[2],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Detail servis',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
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
            ],
          ),
        );
      default:
        final linked = reminders.where((r) => r.id == _reminderId);
        final hasReceipt = _pickedImagePath != null ||
            (!_removeReceipt && _ex?.receiptImagePath != null);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Periksa kembali',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            AppCard(
              child: Column(
                children: [
                  SummaryRow(label: 'Kendaraan', value: widget.vehicle.name),
                  SummaryRow(
                      label: 'Jenis', value: ServiceCategory.label(_category)),
                  SummaryRow(label: 'Judul', value: _title.text.trim()),
                  SummaryRow(label: 'Tanggal', value: formatDate(_date)),
                  SummaryRow(
                      label: 'Odometer',
                      value: formatKm(parseInt(_odo.text) ?? 0)),
                  SummaryRow(
                      label: 'Total biaya',
                      value: formatRupiah(parseInt(_cost.text) ?? 0)),
                  if (_workshop.text.trim().isNotEmpty)
                    SummaryRow(label: 'Bengkel', value: _workshop.text.trim()),
                  if (linked.isNotEmpty)
                    SummaryRow(
                        label: 'Pengingat selesai', value: linked.first.title),
                  if (_notes.text.trim().isNotEmpty)
                    SummaryRow(label: 'Catatan', value: _notes.text.trim()),
                  SummaryRow(
                      label: 'Foto struk', value: hasReceipt ? 'Ada' : 'Tidak ada'),
                ],
              ),
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final reminders =
        (ref.watch(remindersProvider(widget.vehicle.id)).value ?? const [])
            .where((r) => !r.isCompleted || r.id == _reminderId)
            .toList();
    final last = _step == 3;

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_ex == null ? 'Catat Servis' : 'Ubah Servis'),
          leading: BackButton(onPressed: _back),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: StepHeader(steps: _steps, current: _step),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  Text(widget.vehicle.name,
                      style: const TextStyle(color: AppColors.textMuted)),
                  const SizedBox(height: 10),
                  _stepBody(reminders),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Row(
                  children: [
                    if (_step > 0) ...[
                      Expanded(
                        flex: 2,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(54)),
                          onPressed: _saving ? null : _back,
                          child: const Text('Kembali'),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      flex: 3,
                      child: FilledButton(
                        onPressed: _saving ? null : _next,
                        child: Text(_saving
                            ? 'Menyimpan...'
                            : last
                                ? 'Simpan'
                                : 'Lanjut'),
                      ),
                    ),
                  ],
                ),
              ),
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
