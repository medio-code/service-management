import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/common.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busy = false;

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final file = await ref.read(backupServiceProvider).exportBackup();
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path)],
        text: 'Backup JejakKM',
      ));
    } catch (e) {
      if (mounted) showSnack(context, 'Backup gagal: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Membuka pemilih file Android: pilih Google Drive (akun Gmail yang
  /// diinginkan) sebagai lokasi simpan. Tanpa login di dalam aplikasi.
  Future<void> _saveToDrive() async {
    setState(() => _busy = true);
    try {
      final file = await ref.read(backupServiceProvider).exportBackup();
      final saved = await FilePicker.saveFile(
        dialogTitle: 'Simpan backup (pilih Google Drive)',
        fileName: file.uri.pathSegments.last,
        bytes: await file.readAsBytes(),
        mimeType: 'application/zip',
      );
      if (mounted && saved != null) showSnack(context, 'Backup tersimpan');
    } catch (e) {
      if (mounted) showSnack(context, 'Backup gagal: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );
    final path = picked.isEmpty ? null : picked.first.path;
    if (path == null || !mounted) return;

    final ok = await confirmDialog(
      context,
      title: 'Pulihkan backup?',
      message:
          'Seluruh data saat ini akan DIGANTI dengan isi backup. Tindakan ini tidak dapat dibatalkan.',
      confirmLabel: 'Pulihkan',
    );
    if (!ok) return;

    setState(() => _busy = true);
    try {
      await ref.read(backupServiceProvider).importBackup(File(path));
      await ref.read(reminderRepositoryProvider).rescheduleAll();
      if (mounted) showSnack(context, 'Data berhasil dipulihkan');
    } catch (e) {
      if (mounted) showSnack(context, 'Restore gagal: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        children: [
          const Text('Data',
              style: TextStyle(
                  color: AppColors.textMuted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          MenuRow(
            icon: Icons.cloud_upload_outlined,
            title: 'Backup ke Google Drive',
            subtitle: 'Pilih Drive & akun Gmail saat menyimpan (data + foto struk)',
            onTap: _busy ? () {} : _saveToDrive,
          ),
          const SizedBox(height: 10),
          MenuRow(
            icon: Icons.share_outlined,
            title: 'Bagikan backup',
            subtitle: 'Kirim file ZIP lewat aplikasi lain',
            onTap: _busy ? () {} : _export,
          ),
          const SizedBox(height: 10),
          MenuRow(
            icon: Icons.download_outlined,
            title: 'Restore data',
            subtitle: 'Pilih file ZIP dari Google Drive atau penyimpanan',
            onTap: _busy ? () {} : _import,
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: Center(child: CircularProgressIndicator()),
            ),
          const SizedBox(height: 28),
          const Text('Tentang',
              style: TextStyle(
                  color: AppColors.textMuted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          const AppCard(
            child: Text(
              'JejakKM v1.0\nData tersimpan lokal di perangkat. '
              'Lakukan backup berkala agar data aman.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}
