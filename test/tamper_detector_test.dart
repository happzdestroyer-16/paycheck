import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:paycheck/services/tamper_detector.dart';

void main() {
  group('TamperDetector preprocessing', () {
    test('generates 4 float32 RGB [224, 224, 3] inputs normalized to [0, 1]', () {
      // Create a synthetic 1080x2400 receipt-sized image with distinct zone colors:
      // top strip: red (255, 0, 0), middle strip: green (0, 255, 0), bottom strip: blue (0, 0, 255)
      final image = img.Image(width: 1080, height: 2400);
      img.fill(image, color: img.ColorRgb8(128, 128, 128));
      img.fillRect(
        image,
        x1: 0,
        y1: 0,
        x2: 1080,
        y2: 448,
        color: img.ColorRgb8(255, 0, 0),
      );
      img.fillRect(
        image,
        x1: 0,
        y1: 976,
        x2: 1080,
        y2: 1424,
        color: img.ColorRgb8(0, 255, 0),
      );
      img.fillRect(
        image,
        x1: 0,
        y1: 1952,
        x2: 1080,
        y2: 2400,
        color: img.ColorRgb8(0, 0, 255),
      );

      final encoded = Uint8List.fromList(img.encodePng(image));
      final passes = TamperDetector.preparePassInputsForTest(encoded);

      expect(passes.length, 4);
      for (final tensor in passes) {
        expect(tensor.length, 224 * 224 * 3);
        expect(tensor.every((v) => v >= 0.0 && v <= 1.0), isTrue);
      }

      // Top strip (pass 1) center pixel should be pure red [1.0, 0.0, 0.0]
      final centerOffset = (112 * 224 + 112) * 3;
      expect(passes[1][centerOffset], closeTo(1.0, 0.01));
      expect(passes[1][centerOffset + 1], closeTo(0.0, 0.01));
      expect(passes[1][centerOffset + 2], closeTo(0.0, 0.01));

      // Middle strip (pass 2) center pixel should be pure green [0.0, 1.0, 0.0]
      expect(passes[2][centerOffset], closeTo(0.0, 0.01));
      expect(passes[2][centerOffset + 1], closeTo(1.0, 0.01));
      expect(passes[2][centerOffset + 2], closeTo(0.0, 0.01));

      // Bottom strip (pass 3) center pixel should be pure blue [0.0, 0.0, 1.0]
      expect(passes[3][centerOffset], closeTo(0.0, 0.01));
      expect(passes[3][centerOffset + 1], closeTo(0.0, 0.01));
      expect(passes[3][centerOffset + 2], closeTo(1.0, 0.01));
    });

    test('converts indexed-color palette PNGs before bilinear resizing', () {
      final paletted = img.Image(
        width: 450,
        height: 450,
        numChannels: 3,
        withPalette: true,
      );
      paletted.palette!.setRgb(0, 255, 0, 0);
      paletted.palette!.setRgb(1, 0, 0, 255);
      for (int y = 0; y < 450; y++) {
        for (int x = 0; x < 450; x++) {
          paletted.setPixelIndex(x, y, x.isEven ? 0 : 1);
        }
      }

      final encoded = Uint8List.fromList(img.encodePng(paletted));
      final passes = TamperDetector.preparePassInputsForTest(encoded);

      expect(passes.length, 4);
      // Linear interpolation of alternating red & blue vertical stripes blends
      // channels on fractional coordinates (impossible with nearest-neighbor).
      bool hasBlendedPixel = false;
      for (int x = 100; x <= 124; x++) {
        final offset = (112 * 224 + x) * 3;
        final r = passes.first[offset];
        final b = passes.first[offset + 2];
        if (r > 0.05 && b > 0.05) {
          hasBlendedPixel = true;
          break;
        }
      }
      expect(hasBlendedPixel, isTrue);
    });

    test('runs 4-pass preprocessing inside Isolate.run without capturing unsendable fields', () async {
      final image = img.Image(width: 600, height: 1200);
      img.fill(image, color: img.ColorRgb8(64, 128, 192));
      final encoded = Uint8List.fromList(img.encodePng(image));

      final detector = TamperDetector();
      final passes = await detector.preparePassInputsInIsolateForTest(encoded);

      expect(passes.length, 4);
      for (final tensor in passes) {
        expect(tensor.length, 224 * 224 * 3);
      }
    });
  });
}
