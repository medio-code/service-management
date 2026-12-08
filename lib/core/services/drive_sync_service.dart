import 'dart:io';

import 'package:googleapis/drive/v3.dart' as drive;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'backup_service.dart';
import 'google_account_service.dart';

class DriveBackupInfo {
  final DateTime modifiedAt;
  final int sizeBytes;
  const DriveBackupInfo(this.modifiedAt, this.sizeBytes);
}

/// Sinkronisasi = satu berkas backup ZIP di folder tersembunyi Drive milik
/// akun yang dipakai login. Unggah menimpa berkas lama; unduh mengganti data
/// lokal (terakhir menang, bukan penggabungan).
class DriveSyncService {
  static const fileName = 'backup_servis_kendaraan.zip';

  final GoogleAccountService _auth;
  final BackupService _backup;
  DriveSyncService(this._auth, this._backup);

  Future<T> _withApi<T>(Future<T> Function(drive.DriveApi api) body) async {
    final client = await _auth.driveClient();
    try {
      return await body(drive.DriveApi(client));
    } finally {
      client.close();
    }
  }

  Future<drive.File?> _find(drive.DriveApi api) async {
    final res = await api.files.list(
      spaces: 'appDataFolder',
      q: "name = '$fileName' and trashed = false",
      $fields: 'files(id,modifiedTime,size)',
      orderBy: 'modifiedTime desc',
      pageSize: 1,
    );
    final files = res.files;
    return (files == null || files.isEmpty) ? null : files.first;
  }

  Future<DriveBackupInfo?> latest() => _withApi((api) async {
        final f = await _find(api);
        if (f == null || f.modifiedTime == null) return null;
        return DriveBackupInfo(
            f.modifiedTime!.toLocal(), int.tryParse(f.size ?? '') ?? 0);
      });

  /// Mengunggah backup terbaru. Mengembalikan waktu unggah.
  Future<DateTime> upload() async {
    final zip = await _backup.exportBackup();
    try {
      return await _withApi((api) async {
        final media = drive.Media(zip.openRead(), await zip.length());
        final existing = await _find(api);
        final result = existing == null
            ? await api.files.create(
                drive.File(name: fileName, parents: ['appDataFolder']),
                uploadMedia: media,
                $fields: 'modifiedTime',
              )
            : await api.files.update(
                drive.File(),
                existing.id!,
                uploadMedia: media,
                $fields: 'modifiedTime',
              );
        return (result.modifiedTime ?? DateTime.now()).toLocal();
      });
    } finally {
      if (await zip.exists()) await zip.delete();
    }
  }

  /// Mengunduh backup dan MENGGANTI seluruh data lokal. Return false jika
  /// belum ada backup di Drive.
  Future<bool> download() async {
    final tmp = await getTemporaryDirectory();
    final out = File(p.join(tmp.path, 'restore_drive.zip'));
    try {
      final found = await _withApi((api) async {
        final f = await _find(api);
        if (f == null) return false;
        final media = await api.files.get(f.id!,
            downloadOptions: drive.DownloadOptions.fullMedia) as drive.Media;
        final sink = out.openWrite();
        await media.stream.pipe(sink);
        return true;
      });
      if (!found) return false;
      await _backup.importBackup(out);
      return true;
    } finally {
      if (await out.exists()) await out.delete();
    }
  }
}
