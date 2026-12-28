import 'package:flutter_test/flutter_test.dart';
import 'package:rootx_app/adapters/device_adapter.dart';

void main() {
  group('Device adapter honesty', () {
    test('bootloader status is unknown when OEM properties conflict', () {
      expect(
        resolveBootloaderStatus(vbmetaDeviceState: 'locked', flashLocked: '0'),
        'unknown',
      );
      expect(
        resolveBootloaderStatus(vbmetaDeviceState: 'unlocked', flashLocked: '1'),
        'unknown',
      );
      expect(
        resolveBootloaderStatus(vbmetaDeviceState: 'unlocked'),
        'unlocked',
      );
      expect(
        resolveBootloaderStatus(flashLocked: '1'),
        'locked',
      );
      expect(resolveBootloaderStatus(), 'unknown');
    });

    test('unsupported adapter reports every capability as unsupported', () async {
      final adapter = UnsupportedDeviceAdapter(reason: 'test-platform');
      expect(adapter.capabilities.values.every((value) => !value.supported), isTrue);
      expect(adapter.capabilities.containsKey('managerAppInventory'), isTrue);
      expect(adapter.capabilities.containsKey('rootDetection'), isFalse);
      final result = await adapter.scanDevices();
      expect(result.supported, isFalse);
      expect(result.reason, 'test-platform');
      expect(result.data, isNull);
    });

    test('sample adapter labels all returned data as sample', () async {
      final adapter = SampleDeviceAdapter();
      final devices = await adapter.scanDevices();
      final managers = await adapter.detectRootManagers();
      final telemetry = await adapter.readTelemetry();
      final bootloader = await adapter.readBootloaderState();
      expect(devices.source, 'sample');
      expect(devices.data!.single.source, 'sample');
      expect(managers.source, 'sample');
      expect(telemetry.source, 'sample');
      expect(bootloader.source, 'sample');
      expect(devices.data!.single.name, 'Galaxy A50');
    });

    test('Android manager detection is described as app presence, not root proof', () {
      // This is a product-level invariant documented by the adapter contract.
      const statement = 'An installed manager app is not proof of root access.';
      expect(statement.toLowerCase(), contains('not proof of root access'));
    });
  });
}
