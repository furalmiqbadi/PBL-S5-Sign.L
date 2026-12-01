import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:koni_jxl_flutter/koni_jxl_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Foto Sign.L dapat dikodekan dan ditampilkan sebagai JPEG XL', () async {
    final source = await File('assets/images/f.jpg').readAsBytes();
    final codec = await ui.instantiateImageCodec(source, targetWidth: 320);
    final frame = await codec.getNextFrame();
    try {
      final encoded = await encodeJxlLossyFromUiImage(frame.image);
      expect(encoded.length, lessThanOrEqualTo(1000000));
      final decoded = await decodeJxlToUiImage(encoded);
      try {
        expect(decoded.width, frame.image.width);
        expect(decoded.height, frame.image.height);
      } finally {
        decoded.dispose();
      }
    } finally {
      frame.image.dispose();
      codec.dispose();
    }
  });
}
