import 'package:flutter_test/flutter_test.dart';
import 'package:rootx_app/core/rootx_settings.dart';

void main() {
  group('ROOTX settings compatibility', () {
    test('defaults exactly mirror the web core', () {
      expect(RootxSettings.defaults.theme, 'light');
      expect(RootxSettings.defaults.glass, 1.0);
      expect(RootxSettings.defaults.blur, 30.0);
      expect(RootxSettings.defaults.motion, isTrue);
      expect(RootxSettings.defaults.transparency, isTrue);
      expect(RootxSettings.defaults.contrast, 'normal');
      expect(RootxSettings.defaults.language, 'fa');
      expect(RootxSettings.defaults.telemetrySample, isFalse);
    });

    test('clamps glass and blur to the web-core limits', () {
      final value = RootxSettings.fromMap({'glass': 2.0, 'blur': -5});
      expect(value.glass, rootxMaxGlass);
      expect(value.blur, rootxMinBlur);
    });

    test('accepts numeric strings and rejects non-finite numbers', () {
      final value = RootxSettings.fromMap({'glass': '0.8trailing-text', 'blur': 'NaN'});
      expect(value.glass, 0.8);
      expect(value.blur, RootxSettings.defaults.blur);
    });

    test('invalid enums and booleans fall back to the base values', () {
      final base = RootxSettings.defaults.copyWith(theme: 'dark', motion: false);
      final value = RootxSettings.fromMap(
        {'theme': 'neon', 'motion': 'false'},
        base: base,
      );
      expect(value.theme, 'dark');
      expect(value.motion, isFalse);
    });

    test('drops unknown keys and round-trips through JSON', () {
      final value = RootxSettings.fromMap({'glass': 1.2, 'unknown': 'drop-me'});
      final decoded = RootxSettings.fromJsonString(value.toJsonString());
      expect(decoded.glass, 1.2);
      expect(decoded.toMap().containsKey('unknown'), isFalse);
    });

    test('corrupt JSON returns defaults', () {
      expect(RootxSettings.fromJsonString('{broken').toMap(),
          RootxSettings.defaults.toMap());
    });

    test('auto theme follows system brightness', () {
      expect(resolveRootxTheme('auto', prefersDark: true), 'dark');
      expect(resolveRootxTheme('auto', prefersDark: false), 'light');
      expect(resolveRootxTheme('dark', prefersDark: false), 'dark');
    });
  });

  group('ROOTX activity log', () {
    test('prepends entries, trims messages and caps at 60', () {
      var entries = <RootxActivityEntry>[];
      for (var i = 0; i < 65; i++) {
        entries = RootxActivityEntry.add(entries, message: ' item $i ');
      }
      expect(entries.length, rootxMaxActivityEntries);
      expect(entries.first.message, 'item 64');
    });

    test('rejects empty message and normalizes invalid kind', () {
      final empty = RootxActivityEntry.add([], message: '   ');
      expect(empty, isEmpty);
      final value = RootxActivityEntry.add([], message: 'ok', kind: 'bad');
      expect(value.single.kind, 'info');
    });

    test('activity serializes and parses safely', () {
      final entries = RootxActivityEntry.add([], message: 'Saved', kind: 'ok');
      final parsed = RootxActivityEntry.parse(RootxActivityEntry.serialize(entries));
      expect(parsed.single.message, 'Saved');
      expect(parsed.single.kind, 'ok');
      expect(RootxActivityEntry.parse('not-json'), isEmpty);
    });
  });
}
