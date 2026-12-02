import 'dart:typed_data';

/// An image chosen by the user, held in memory as bytes so it works identically on Web and Android.
class PickedImage {
  const PickedImage({required this.bytes, required this.name, this.mimeType});
  final Uint8List bytes;
  final String name;
  final String? mimeType;
  int get size => bytes.lengthInBytes;
}
