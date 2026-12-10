import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

Future<void> shareTextFile(String fileName, String contents, String mime) async {
  final dir = await getTemporaryDirectory();
  final path = '${dir.path}/$fileName';
  await File(path).writeAsString(contents);
  await SharePlus.instance.share(ShareParams(files: <XFile>[XFile(path, mimeType: mime)], subject: 'Calyx'));
}
