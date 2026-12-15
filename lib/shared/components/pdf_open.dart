import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/widgets/feedback.dart';

/// Saves a server-rendered PDF to the app's private cache and opens it in the
/// device's PDF viewer.
Future<void> openPdf(BuildContext context, Future<Uint8List> Function() download, String name) => openDownload(context, download, name, 'application/pdf');

/// The same for any stored file, such as the photo of a bill.
Future<void> openDownload(BuildContext context, Future<Uint8List> Function() download, String name, String mime) async {
  try {
    final bytes = await download();
    final dir = await getTemporaryDirectory();
    final safe = name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-');
    final ext = switch (mime) { 'image/png' => 'png', 'image/jpeg' => 'jpg', _ => 'pdf' };
    final file = File('${dir.path}/$safe.$ext');
    await file.writeAsBytes(bytes, flush: true);
    final result = await OpenFilex.open(file.path, type: mime);
    if (result.type != ResultType.done && context.mounted) Toast.show(context, mime == 'application/pdf' ? 'Install a PDF viewer to open this file.' : "This phone can't open the file.");
  } catch (e) {
    if (context.mounted) Toast.error(context, e);
  }
}
