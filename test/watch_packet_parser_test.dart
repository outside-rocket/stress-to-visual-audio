import 'package:flutter_test/flutter_test.dart';
import 'package:mestra/services/watch_ble_service.dart';

void main() {
  group('WatchPacketParser', () {
    test('parses valid heart rate packet (0xE5)', () {
      final update = WatchPacketParser.parse(const [0xE5, 0x11, 0x00, 78]);
      expect(update.heartRate, 78);
      expect(update.spo2, isNull);
      expect(update.watchStress, isNull);
      expect(update.battery, isNull);
    });

    test('ignores zero heart rate packet', () {
      final update = WatchPacketParser.parse(const [0xE5, 0x11, 0x00, 0x00]);
      expect(update.hasAnyField, isFalse);
    });

    test('parses valid SpO2 packet (0x34) and sets timestamp', () {
      final ts = DateTime(2026, 12, 11, 10, 0, 0);
      final update = WatchPacketParser.parse(
        const [0x34, 0x00, 0x00, 98],
        timestamp: ts,
      );
      expect(update.spo2, 98);
      expect(update.spo2Timestamp, ts);
    });

    test('ignores 0xFF and 0x00 SpO2 packets', () {
      expect(
        WatchPacketParser.parse(const [0x34, 0x00, 0x00, 0xFF]).hasAnyField,
        isFalse,
      );
      expect(
        WatchPacketParser.parse(const [0x34, 0x00, 0x00, 0x00]).hasAnyField,
        isFalse,
      );
    });

    test('parses valid stress packet (0x44) and ignores 0xFF', () {
      final valid = WatchPacketParser.parse(const [0x44, 0x00, 0x00, 54]);
      expect(valid.watchStress, 54);

      final invalid = WatchPacketParser.parse(const [0x44, 0x00, 0x00, 0xFF]);
      expect(invalid.hasAnyField, isFalse);
    });

    test('parses battery packet (0xA2) and clamps to 0..100', () {
      final battery = WatchPacketParser.parse(const [0xA2, 86, 0x01]);
      expect(battery.battery, 86);

      final clamped = WatchPacketParser.parse(const [0xA2, 120, 0x01]);
      expect(clamped.battery, 100);
    });

    test('ignores empty or malformed short frames safely', () {
      expect(WatchPacketParser.parse(const []).hasAnyField, isFalse);
      expect(WatchPacketParser.parse(const [0xE5, 0x11, 0x00]).hasAnyField,
          isFalse);
      expect(WatchPacketParser.parse(const [0xA2]).hasAnyField, isFalse);
    });
  });
}
