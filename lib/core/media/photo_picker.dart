import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../api/chat.dart';

/// The app downscales photos before sending: both sides are at most this many pixels.
const maxChatPhotoSide = 1280;
const chatPhotoQuality = 85;

/// Where the photo comes from: the system camera or the system photo picker/gallery.
enum PhotoSource { camera, gallery }

/// Picks one photo for the chat and returns it cleaned: at most 1280 px on either side, metadata stripped.
/// Android keeps pictures with transparency (which includes screenshots) as PNG; everything else comes back as JPEG.
abstract class PhotoPicker {
  Future<ChatPhoto?> pick(PhotoSource source);
}

class SystemPhotoPicker implements PhotoPicker {
  SystemPhotoPicker({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<ChatPhoto?> pick(PhotoSource source) async {
    // System camera / Android photo picker through image_picker: no camera or storage permission is requested.
    // maxWidth/maxHeight/imageQuality make image_picker decode, downscale and re-encode the image.
    final file = await _picker.pickImage(
      source: source == PhotoSource.camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: maxChatPhotoSide.toDouble(),
      maxHeight: maxChatPhotoSide.toDouble(),
      imageQuality: chatPhotoQuality,
      requestFullMetadata: false,
    );
    if (file == null) return null;
    return cleanChatPhoto(await file.readAsBytes());
  }
}

const _pngMagic = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

/// Strips metadata from a picked picture. Throws [FormatException] when it is neither a PNG nor a JPEG.
ChatPhoto cleanChatPhoto(Uint8List bytes) {
  final png = bytes.length > 8 && Iterable<int>.generate(8).every((i) => bytes[i] == _pngMagic[i]);
  return png
      ? ChatPhoto(bytes: stripPngMetadata(bytes), mimeType: 'image/png')
      : ChatPhoto(bytes: stripJpegMetadata(bytes));
}

/// Drops the PNG chunks that can carry text, EXIF or times, and anything after the end chunk.
Uint8List stripPngMetadata(Uint8List bytes) {
  const metadata = {'eXIf', 'tEXt', 'zTXt', 'iTXt', 'tIME'};
  final out = BytesBuilder(copy: false)..add(_pngMagic);
  final data = ByteData.sublistView(bytes);
  var i = 8;
  while (i + 12 <= bytes.length) {
    final end = i + 12 + data.getUint32(i);
    if (end > bytes.length) break;
    final type = String.fromCharCodes(bytes, i + 4, i + 8);
    if (!metadata.contains(type)) out.add(Uint8List.sublistView(bytes, i, end));
    if (type == 'IEND') return out.toBytes();
    i = end;
  }
  throw const FormatException('bad_png');
}

final photoPickerProvider = Provider<PhotoPicker>((_) => SystemPhotoPicker());

/// Removes EXIF/XMP/IPTC/comment metadata from a JPEG without re-encoding the image data. Keeps only the JFIF/Adobe
/// application segments and the image itself, and drops bytes after the end marker (which can carry extra metadata).
/// The EXIF Orientation tag is kept alone in a minimal APP1 segment (when it is not 1): Android's image_picker keeps
/// camera pixels unrotated and relies on that tag, while location and all other EXIF data still go.
/// Throws [FormatException] when [bytes] is not a JPEG.
Uint8List stripJpegMetadata(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) {
    throw const FormatException('not_jpeg');
  }
  final out = BytesBuilder(copy: false)..add([0xFF, 0xD8]);
  var orientationKept = false;
  var i = 2;
  while (i < bytes.length) {
    if (bytes[i] != 0xFF) throw const FormatException('bad_jpeg');
    while (i < bytes.length && bytes[i] == 0xFF) {
      i++;
    }
    if (i >= bytes.length) throw const FormatException('bad_jpeg');
    final marker = bytes[i++];
    if (marker == 0xD9) {
      out.add([0xFF, 0xD9]);
      return out.toBytes();
    }
    if (marker == 0xDA) {
      // Start of scan: keep the header and the entropy-coded image through EOI, dropping anything after EOI.
      out.add([0xFF, marker]);
      final rest = Uint8List.sublistView(bytes, i);
      final end = _findEoi(rest);
      if (end < 0) {
        out.add(rest);
      } else {
        out.add(Uint8List.sublistView(rest, 0, end + 2));
      }
      return out.toBytes();
    }
    if (i + 2 > bytes.length) throw const FormatException('bad_jpeg');
    final length = (bytes[i] << 8) | bytes[i + 1];
    if (length < 2 || i + length > bytes.length) throw const FormatException('bad_jpeg');
    // APP1 (EXIF/XMP), APP2-APP13 (ICC/IPTC/etc.), APP15 and COM are metadata; APP0 (JFIF) and APP14 (Adobe) are kept.
    if (marker == 0xE1 && !orientationKept) {
      final orientation = _jpegExifOrientation(bytes, i + 2, i + length);
      if (orientation != null && orientation != 1) {
        out.add(_minimalExifOrientation(orientation));
        orientationKept = true;
      }
    }
    final metadata = marker == 0xFE || (marker >= 0xE1 && marker <= 0xED) || marker == 0xEF;
    if (!metadata) {
      out.add([0xFF, marker]);
      out.add(Uint8List.sublistView(bytes, i, i + length));
    }
    i += length;
  }
  throw const FormatException('bad_jpeg');
}

int _findEoi(Uint8List bytes) {
  for (var i = 0; i + 1 < bytes.length; i++) {
    if (bytes[i] == 0xFF && bytes[i + 1] == 0xD9) return i;
  }
  return -1;
}

/// Reads the EXIF Orientation tag (0x0112) from one APP1 payload [start, end), or null when there is none.
int? _jpegExifOrientation(Uint8List bytes, int start, int end) {
  if (end - start < 14) return null;
  const exifHead = [0x45, 0x78, 0x69, 0x66, 0x00, 0x00]; // Exif\0\0
  for (var k = 0; k < exifHead.length; k++) {
    if (bytes[start + k] != exifHead[k]) return null;
  }
  final tiff = start + 6;
  final little = bytes[tiff] == 0x49 && bytes[tiff + 1] == 0x49;
  final big = bytes[tiff] == 0x4D && bytes[tiff + 1] == 0x4D;
  if (!little && !big) return null;
  int u16(int at) => little ? bytes[at] | (bytes[at + 1] << 8) : (bytes[at] << 8) | bytes[at + 1];
  int u32(int at) => little
      ? bytes[at] | (bytes[at + 1] << 8) | (bytes[at + 2] << 16) | (bytes[at + 3] << 24)
      : (bytes[at] << 24) | (bytes[at + 1] << 16) | (bytes[at + 2] << 8) | bytes[at + 3];
  if (u16(tiff + 2) != 42) return null;
  final ifd = tiff + u32(tiff + 4);
  if (ifd < tiff || ifd + 2 > end) return null;
  final count = u16(ifd);
  for (var n = 0; n < count; n++) {
    final entry = ifd + 2 + n * 12;
    if (entry + 12 > end) break;
    if (u16(entry) != 0x0112) continue;
    if (u16(entry + 2) != 3 || u32(entry + 4) < 1) return null;
    final value = u16(entry + 8);
    return value >= 1 && value <= 8 ? value : null;
  }
  return null;
}

/// A minimal APP1 Exif segment (little-endian) holding only the Orientation tag.
Uint8List _minimalExifOrientation(int orientation) => Uint8List.fromList([
      0xFF, 0xE1, 0x00, 0x22, // marker + length (32-byte payload + 2)
      0x45, 0x78, 0x69, 0x66, 0x00, 0x00, // "Exif\0\0"
      0x49, 0x49, 0x2A, 0x00, 0x08, 0x00, 0x00, 0x00, // II, 42, IFD0 at 8
      0x01, 0x00, // one IFD entry
      0x12, 0x01, 0x03, 0x00, 0x01, 0x00, 0x00, 0x00, orientation & 0xFF, 0x00, 0x00, 0x00, // Orientation SHORT
      0x00, 0x00, 0x00, 0x00, // no next IFD
    ]);
