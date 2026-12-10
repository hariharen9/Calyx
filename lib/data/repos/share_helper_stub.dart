import 'dart:convert';
import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

Future<void> shareTextFile(String fileName, String contents, String mime) async {
  final bytes = Uint8List.fromList(utf8.encode(contents));
  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[XFile.fromData(bytes, name: fileName, mimeType: mime)],
      subject: 'Calyx',
    ),
  );
}
