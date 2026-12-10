import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';

import 'auth_service.dart';

Future<Uint8List> prepareCheckInPhoto(String path) async {
  final bytes = await FlutterImageCompress.compressWithFile(
    path,
    minWidth: 1600,
    minHeight: 1600,
    quality: 80,
    format: CompressFormat.jpeg,
  );
  if (bytes == null) {
    throw const ApiException(
      message: 'No se pudo procesar tu foto. Intenta de nuevo.',
      statusCode: 0,
    );
  }
  return bytes;
}
