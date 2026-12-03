import 'dart:io';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class PickedCompressedAttachment {
  const PickedCompressedAttachment({
    required this.id,
    required this.localPath,
    required this.fileName,
    required this.sizeBytes,
  });

  final String id;
  final String localPath;
  final String fileName;
  final int sizeBytes;
}

class AttachmentService {
  final ImagePicker _picker = ImagePicker();
  static const _uuid = Uuid();

  Future<PickedCompressedAttachment?> pickAndCompress(ImageSource source) async {
    final picked = await _picker.pickImage(source: source);
    if (picked == null) return null;

    final docsDir = await getApplicationDocumentsDirectory();
    final attDir = Directory(p.join(docsDir.path, 'attachments'));
    if (!await attDir.exists()) {
      await attDir.create(recursive: true);
    }

    final id = _uuid.v4();
    final targetName = 'receipt_$id.jpg';
    final targetPath = p.join(attDir.path, targetName);

    final compressed = await FlutterImageCompress.compressAndGetFile(
      picked.path,
      targetPath,
      minWidth: 1440,
      minHeight: 1440,
      quality: 78,
      format: CompressFormat.jpeg,
    );

    final finalFile = File(compressed?.path ?? picked.path);
    if (compressed == null) {
      await finalFile.copy(targetPath);
    }
    final storedFile = File(targetPath);
    final size = await storedFile.length();

    return PickedCompressedAttachment(
      id: id,
      localPath: targetPath,
      fileName: targetName,
      sizeBytes: size,
    );
  }
}
