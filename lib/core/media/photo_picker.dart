import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../api/chat.dart';

/// The app downscales photos before sending: both sides are at most this many pixels.
const maxChatPhotoSide = 1280;
const chatPhotoQuality = 85;

/// Picks one photo for the chat and returns it cleaned: at most 1280 px on either side, metadata stripped.
/// Android keeps pictures with transparency (which includes screenshots) as PNG; everything else comes back as JPEG.
abstract class PhotoPicker {
  Future<ChatPhoto?> pick();
}

class GalleryPhotoPicker implements PhotoPicker {
  GalleryPhotoPicker({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<ChatPhoto?> pick() async {
    // Android's system photo picker through image_picker: no storage permission is requested.
    // maxWidth/maxHeight/imageQuality make image_picker decode, downscale and re-encode the image as JPEG.
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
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

final photoPickerProvider = Provider<PhotoPicker>((_) => GalleryPhotoPicker());

/// Removes EXIF/XMP/IPTC/comment metadata from a JPEG without re-encoding the image data. Keeps only the JFIF/Adobe
/// application segments and the image itself, and drops bytes after the end marker (which can carry extra metadata).
/// Throws [FormatException] when [bytes] is not a JPEG.
Uint8List stripJpegMetadata(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) {
    throw const FormatException('not_jpeg');
  }
  final out = BytesBuilder(copy: false)..add([0xFF, 0xD8]);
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
