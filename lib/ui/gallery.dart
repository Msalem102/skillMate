part of '../main.dart';

// Verify dimensions and decode a frame. A readable header alone cannot
// tell us whether a device can actually display the image.
Future<void> validatePhoto(Uint8List bytes) async {
  (await _decodePhoto(bytes)).dispose();
}

Future<ui.Image> _decodePhoto(Uint8List bytes) async {
  if (bytes.length > 400000 ||
      bytes.length < 8 ||
      !(bytes[0] == 137 && bytes[1] == 80 ||
          bytes[0] == 255 && bytes[1] == 216)) {
    throw 'Choose a PNG or JPEG up to 400 KB.';
  }
  // Encoded ImageDescriptor.width and height are unavailable on Flutter web.
  // The size callback works on both web and mobile and owns the buffer.
  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromUint8List(bytes),
    getTargetSize: (width, height) {
      if (width > 950 || height > 950) {
        throw 'Choose an image up to 950 × 950 pixels.';
      }
      return const ui.TargetImageSize();
    },
  );
  try {
    if (codec.frameCount != 1) throw 'Choose a still image.';
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

// Store only the centered square shown in the editor. Re-encoding the pixels
// also discards the original file's metadata, including location information.
Future<Uint8List> profileThumbnail(Uint8List bytes) async {
  final image = await _decodePhoto(bytes);
  const size = 192;
  try {
    final side = math.min(image.width, image.height).toDouble();
    final source = Rect.fromCenter(
      center: Offset(image.width / 2, image.height / 2),
      width: side,
      height: side,
    );
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      image,
      source,
      const Rect.fromLTWH(0, 0, 192, 192),
      Paint()..filterQuality = FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    try {
      final thumbnail = await picture.toImage(size, size);
      try {
        final data = await thumbnail.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) throw 'Could not prepare this picture.';
        return Uint8List.sublistView(data);
      } finally {
        thumbnail.dispose();
      }
    } finally {
      picture.dispose();
    }
  } finally {
    image.dispose();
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
