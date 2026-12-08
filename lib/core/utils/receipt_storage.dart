import 'dart:io';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Database hanya menyimpan nama file; path absolut berubah setelah restore.
class ReceiptStorage {
  static Future<Directory> directory() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'receipts'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Mengompres lalu menyimpan; mengembalikan nama file untuk disimpan di DB.
  static Future<String> saveCompressed(String sourcePath) async {
    final dir = await directory();
    final name = '${DateTime.now().microsecondsSinceEpoch}.jpg';
    final out = await FlutterImageCompress.compressAndGetFile(
      sourcePath,
      p.join(dir.path, name),
      quality: 75,
      minWidth: 1280,
      minHeight: 1280,
    );
    if (out == null) throw const FileSystemException('Gagal mengompres gambar');
    return name;
  }

  static Future<File> resolve(String fileName) async =>
      File(p.join((await directory()).path, fileName));

  static Future<void> delete(String fileName) async {
    final f = await resolve(fileName);
    if (await f.exists()) await f.delete();
  }
}
