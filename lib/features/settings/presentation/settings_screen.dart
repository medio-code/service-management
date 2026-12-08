import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/providers.dart';
import '../../../core/services/drive_sync_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/common.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busy = false;
  DriveBackupInfo? _driveInfo;
  bool _driveInfoLoaded = false;

  Future<void> _run(Future<void> Function() body, String failPrefix) async {
    setState(() => _busy = true);
    try {
      await body();
    } catch (e) {
      if (mounted) showSnack(context, '$failPrefix: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signIn() => _run(() async {
        await ref.read(googleAccountProvider.notifier).signIn();
        await _refreshDriveInfo();
      }, 'Login gagal');

  Future<void> _signOut() => _run(() async {
        await ref.read(googleAccountProvider.notifier).signOut();
        _driveInfo = null;
        _driveInfoLoaded = false;
      }, 'Keluar gagal');

  Future<void> _refreshDriveInfo() async {
    _driveInfo = await ref.read(driveSyncServiceProvider).latest();
    _driveInfoLoaded = true;
  }

  Future<void> _driveUpload() => _run(() async {
        final at = await ref.read(driveSyncServiceProvider).upload();
        await _refreshDriveInfo();
        if (mounted) {
          showSnack(context, 'Tersimpan di Google Drive (${formatDate(at)})');
        }
      }, 'Sinkron gagal');

  Future<void> _driveRestore() async {
    final ok = await confirmDialog(
      context,
      title: 'Pulihkan dari Google Drive?',
      message:
          'Seluruh data di perangkat ini akan DIGANTI dengan backup di Drive. Tindakan ini tidak dapat dibatalkan.',
      confirmLabel: 'Pulihkan',
    );
    if (!ok) return;
    await _run(() async {
      final found = await ref.read(driveSyncServiceProvider).download();
      if (!found) {
        if (mounted) showSnack(context, 'Belum ada backup di Google Drive');
        return;
      }
      await ref.read(reminderRepositoryProvider).rescheduleAll();
      if (mounted) showSnack(context, 'Data berhasil dipulihkan dari Drive');
    }, 'Restore gagal');
  }

  Widget _accountSection(BuildContext context) {
    final account = ref.watch(googleAccountProvider);
    final configured = ref.watch(googleAccountServiceProvider).isConfigured;

    if (account != null && !_driveInfoLoaded && !_busy) {
      _driveInfoLoaded = true; // cegah pemanggilan berulang
      Future(() async {
        try {
          await _refreshDriveInfo();
        } catch (_) {}
        if (mounted) setState(() {});
      });
    }

    final last = _driveInfo == null
        ? 'Belum ada backup di Drive'
        : 'Backup terakhir: ${formatDate(_driveInfo!.modifiedAt)}';

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Akun Google',
          style: TextStyle(
              color: AppColors.textMuted, fontWeight: FontWeight.w600)),
      const SizedBox(height: 10),
      if (account == null)
        MenuRow(
          icon: Icons.login,
          title: 'Masuk dengan Google',
          subtitle: configured
              ? 'Untuk sinkronisasi data ke Google Drive'
              : 'Belum dikonfigurasi (GOOGLE_SERVER_CLIENT_ID kosong)',
          onTap: (_busy || !configured) ? () {} : _signIn,
        )
      else ...[
        AppCard(
          child: Row(children: [
            const Icon(Icons.account_circle_outlined,
                color: AppColors.accent, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(account.displayName ?? account.email,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(account.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.textMuted)),
                ],
              ),
            ),
            TextButton(
                onPressed: _busy ? null : _signOut, child: const Text('Keluar')),
          ]),
        ),
        const SizedBox(height: 10),
        MenuRow(
          icon: Icons.cloud_upload_outlined,
          title: 'Sinkronkan ke Google Drive',
          subtitle: last,
          onTap: _busy ? () {} : _driveUpload,
        ),
        const SizedBox(height: 10),
        MenuRow(
          icon: Icons.cloud_download_outlined,
          title: 'Pulihkan dari Google Drive',
          subtitle: 'Ganti semua data dengan backup di Drive',
          onTap: _busy ? () {} : _driveRestore,
        ),
      ],
    ]);
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final file = await ref.read(backupServiceProvider).exportBackup();
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path)],
        text: 'Backup Servis Kendaraan',
      ));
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
          _accountSection(context),
          const SizedBox(height: 28),
          const Text('Data',
              style: TextStyle(
                  color: AppColors.textMuted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          MenuRow(
            icon: Icons.upload_file_outlined,
            title: 'Backup data',
            subtitle: 'Simpan ZIP (data + foto struk), bagikan ke Drive',
            onTap: _busy ? () {} : _export,
          ),
          const SizedBox(height: 10),
          MenuRow(
            icon: Icons.download_outlined,
            title: 'Restore data',
            subtitle: 'Ganti semua data dengan file backup',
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
              'Servis Kendaraan v1.0\nData tersimpan lokal di perangkat. '
              'Lakukan backup berkala agar data aman.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}
