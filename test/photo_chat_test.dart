import 'dart:convert';
import 'dart:typed_data';

import 'package:astrodaily/core/api/chat.dart';
import 'package:astrodaily/core/media/photo_picker.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class _FakePhotoPicker implements PhotoPicker {
  _FakePhotoPicker(this.photos);
  final List<ChatPhoto?> photos;
  int calls = 0;

  @override
  Future<ChatPhoto?> pick() async {
    calls++;
    return photos.isEmpty ? null : photos.removeAt(0);
  }
}

// A valid 1x1 PNG, used only to render the preview in widget tests.
final _preview = Uint8List.fromList(base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
));

Finder k(String key) => find.byKey(ValueKey(key));

Uint8List _jpeg({bool exif = false, bool trailing = false}) {
  final out = <int>[0xFF, 0xD8];
  if (exif) {
    // APP1 with an EXIF/GPS marker and a fake location string.
    final payload = [0x45, 0x78, 0x69, 0x66, 0x00, 0x00, ...'GPS 28.65 77.23'.codeUnits];
    out.addAll([0xFF, 0xE1, 0x00, payload.length + 2, ...payload]);
  }
  // APP0 JFIF, kept.
  out.addAll([0xFF, 0xE0, 0x00, 0x06, 0x4A, 0x46, 0x49, 0x46]);
  // A comment (metadata), dropped.
  out.addAll([0xFF, 0xFE, 0x00, 0x07, 0x68, 0x65, 0x6C, 0x6C, 0x6F]);
  // SOS header + entropy-coded scan + EOI.
  out.addAll([0xFF, 0xDA, 0x00, 0x04, 0x01, 0x02, 0x11, 0x22, 0xFF, 0x00, 0x33, 0xFF, 0xD9]);
  if (trailing) out.addAll('TRAILING-METADATA'.codeUnits);
  return Uint8List.fromList(out);
}

void main() {
  test('stripJpegMetadata removes EXIF/location, comments and trailing bytes but keeps the image', () {
    final clean = stripJpegMetadata(_jpeg(exif: true, trailing: true));
    expect(clean.sublist(0, 2), [0xFF, 0xD8]);
    expect(clean.sublist(clean.length - 2), [0xFF, 0xD9]);
    final text = latin1.decode(clean);
    expect(text, isNot(contains('GPS 28.65')));
    expect(text, isNot(contains('hello')));
    expect(text, isNot(contains('TRAILING-METADATA')));
    expect(text, contains('JFIF'));
    // start-of-scan payload is untouched
    expect(clean, containsAllInOrder([0x11, 0x22, 0xFF, 0x00, 0x33, 0xFF, 0xD9]));
    expect(() => stripJpegMetadata(Uint8List.fromList('not a jpeg'.codeUnits)), throwsFormatException);
  });

  testWidgets('attach previews a photo and its first-use notice, sends it with no question, and hides the preview', (tester) async {
    final picker = _FakePhotoPicker([ChatPhoto(bytes: _preview), ChatPhoto(bytes: _preview)]);
    final api = await pumpApp(
      tester,
      prefs: {'rashi': 4},
      overrides: [photoPickerProvider.overrideWithValue(picker)],
    );
    await tapKey(tester, const ValueKey('tab-2'));
    expect(k('ask-attach'), findsOneWidget);
    await tester.tap(k('ask-attach'));
    await tester.pumpAndSettle();
    expect(picker.calls, 1);
    expect(k('ask-photo-preview'), findsOneWidget);
    expect(find.text('Your photo is sent to our AI provider to answer this message and is not saved.'), findsOneWidget);

    await tapKey(tester, const ValueKey('ask-send'));
    expect(api.chatPhotoCalls.single, isNotNull);
    expect(api.chatPhotoCalls.single!.bytes, _preview);
    expect(api.chatSent, ['']); // a photo needs no typed question
    expect(k('ask-photo-preview'), findsNothing);
    expect(find.textContaining('Photo'), findsWidgets);
    final prefs = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first)).read(sharedPreferencesProvider);
    expect(prefs.getBool('photo_notice_seen'), isTrue);

    // The notice is a first-use notice: a later photo in the same install does not repeat it.
    await tester.tap(k('ask-attach'));
    await tester.pumpAndSettle();
    expect(k('ask-photo-preview'), findsOneWidget);
    expect(k('ask-photo-notice'), findsNothing);
    expect(find.text('Your photo is sent to our AI provider to answer this message and is not saved.'), findsNothing);
  });

  testWidgets('remove discards a picked photo without sending anything', (tester) async {
    final picker = _FakePhotoPicker([ChatPhoto(bytes: _preview)]);
    final api = await pumpApp(
      tester,
      prefs: {'rashi': 4},
      overrides: [photoPickerProvider.overrideWithValue(picker)],
    );
    await tapKey(tester, const ValueKey('tab-2'));
    await tester.tap(k('ask-attach'));
    await tester.pumpAndSettle();
    expect(k('ask-photo-preview'), findsOneWidget);
    await tester.tap(k('ask-photo-remove'));
    await tester.pumpAndSettle();
    expect(k('ask-photo-preview'), findsNothing);
    expect(api.chatPhotoCalls, isEmpty);
    await tapKey(tester, const ValueKey('ask-send'));
    expect(api.chatSent, isEmpty); // nothing typed and no photo: nothing sent
  });

  test('a screenshot (PNG) is accepted, with its text and EXIF chunks removed', () {
    List<int> chunk(String type, List<int> data) =>
        [0, 0, 0, data.length, ...type.codeUnits, ...data, 0, 0, 0, 0];
    const magic = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    final png = Uint8List.fromList([
      ...magic,
      ...chunk('IHDR', [1]),
      ...chunk('tEXt', 'secret'.codeUnits),
      ...chunk('eXIf', [9, 9]),
      ...chunk('IDAT', [2]),
      ...chunk('IEND', const []),
      7,
    ]);
    final photo = cleanChatPhoto(png);
    expect(photo.mimeType, 'image/png');
    expect(photo.bytes, [...magic, ...chunk('IHDR', [1]), ...chunk('IDAT', [2]), ...chunk('IEND', const [])]);
  });
}
