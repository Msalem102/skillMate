part of '../main.dart';

// Check dimensions before decoding the first frame. A readable header alone
// cannot tell us whether a phone can actually display the image.
Future<void> validatePhoto(Uint8List bytes) async {
  if (bytes.length > 400000 ||
      bytes.length < 8 ||
      !(bytes[0] == 137 && bytes[1] == 80 ||
          bytes[0] == 255 && bytes[1] == 216)) {
    throw 'Choose a PNG or JPEG up to 400 KB.';
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      if (descriptor.width > 950 || descriptor.height > 950) {
        throw 'Choose an image up to 950 × 950 pixels.';
      }
      final codec = await descriptor.instantiateCodec();
      try {
        if (codec.frameCount != 1) throw 'Choose a still image.';
        final frame = await codec.getNextFrame();
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

Widget galleryImage(String data, {double? size}) {
  const broken = Icon(Icons.broken_image);
  try {
    return Image.memory(
      base64Decode(data),
      width: size,
      height: size,
      fit: size == null ? BoxFit.contain : BoxFit.cover,
      errorBuilder: (_, _, _) => broken,
    );
  } on FormatException {
    return broken;
  }
}
