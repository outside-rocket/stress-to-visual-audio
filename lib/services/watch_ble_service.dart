import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/biometric_snapshot.dart';

/// Parsed payload update from a Fastrack `FT_38091` notification packet.
@immutable
class WatchPacketUpdate {
  const WatchPacketUpdate({
    this.heartRate,
    this.spo2,
    this.spo2Timestamp,
    this.watchStress,
    this.battery,
  });

  final int? heartRate;
  final int? spo2;
  final DateTime? spo2Timestamp;
  final int? watchStress;
  final int? battery;

  bool get hasAnyField =>
      heartRate != null ||
      spo2 != null ||
      watchStress != null ||
      battery != null;
}

/// Pure packet parser for characteristic `000033f2-0000-1000-8000-00805f9b34fb`.
class WatchPacketParser {
  const WatchPacketParser._();

  static WatchPacketUpdate parse(
    List<int> data, {
    DateTime? timestamp,
  }) {
    if (data.isEmpty) {
      return const WatchPacketUpdate();
    }

    final now = timestamp ?? DateTime.now();

    // Heart Rate (0xE5): e5 11 00 [BPM] (ignore 0)
    if (data.length >= 4 &&
        data[0] == 0xE5 &&
        data[1] == 0x11 &&
        data[3] > 0) {
      return WatchPacketUpdate(heartRate: data[3]);
    }

    // SpO2 (0x34): 34 00 00 [SPO2] (ignore 0xFF and 0)
    if (data.length >= 4 &&
        data[0] == 0x34 &&
        data[1] == 0x00 &&
        data[3] != 0xFF &&
        data[3] > 0) {
      return WatchPacketUpdate(
        spo2: data[3],
        spo2Timestamp: now,
      );
    }

    // Stress (0x44): 44 00 00 [STRESS] (ignore 0xFF)
    if (data.length >= 4 &&
        data[0] == 0x44 &&
        data[1] == 0x00 &&
        data[3] != 0xFF) {
      return WatchPacketUpdate(watchStress: data[3]);
    }

    // Battery (0xA2): a2 [BAT] 01
    if (data.length >= 2 && data[0] == 0xA2) {
      return WatchPacketUpdate(battery: data[1].clamp(0, 100));
    }

    return const WatchPacketUpdate();
  }
}

/// Manages BLE scanning, GATT protocol handshake, 15s keep-alive/poll,
/// notification decoding, and auto-reconnect for Fastrack `FT_38091`.
class WatchBleService extends ChangeNotifier {
  WatchBleService({
    void Function(BiometricReadings readings)? onReadingsUpdated,
  }) : _onReadingsUpdated = onReadingsUpdated;

  static const String targetDeviceNamePrefix = 'FT_38091';

  static final Guid serviceUuid = Guid('000055ff-0000-1000-8000-00805f9b34fb');
  static final Guid writeCharacteristicUuid =
      Guid('000033f1-0000-1000-8000-00805f9b34fb');
  static final Guid notifyCharacteristicUuid =
      Guid('000033f2-0000-1000-8000-00805f9b34fb');

  static const List<int> handshakeKeepAliveCmd = <int>[
    0x33,
    0x02,
    0x00,
    0x00,
    0x04,
    0xd2,
  ];
  static const List<int> enableAutoStressCmd = <int>[
    0x44,
    0x03,
    0x01,
    0x00,
    0x01,
  ];
  static const List<int> stressPollCmd = <int>[0x44, 0xfa];

  static const Duration keepAliveInterval = Duration(seconds: 15);
  static const Duration scanTimeout = Duration(seconds: 12);

  final void Function(BiometricReadings readings)? _onReadingsUpdated;

  BleConnectionStatus _status = BleConnectionStatus.disconnected;
  String? _statusDetail;
  BiometricReadings _readings = const BiometricReadings();
  BluetoothDevice? _connectedDevice;
  BluetoothCharacteristic? _writeChar;
  BluetoothCharacteristic? _notifyChar;

  StreamSubscription<BluetoothAdapterState>? _adapterSub;
  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<BluetoothConnectionState>? _connectionSub;
  StreamSubscription<List<int>>? _notifySub;
  Timer? _keepAliveTimer;
  Timer? _reconnectTimer;

  bool _manualDisconnect = false;
  bool _isConnecting = false;
  bool _disposed = false;
  int _reconnectAttempts = 0;

  BleConnectionStatus get status => _status;
  String? get statusDetail => _statusDetail;
  BiometricReadings get readings => _readings;
  String? get connectedDeviceName => _connectedDevice?.platformName;

  /// Requests runtime BLE & Location permissions and starts scanning if granted.
  Future<bool> requestPermissionsAndStart() async {
    final granted = await ensurePermissions();
    if (!granted) {
      _setStatus(
        BleConnectionStatus.permissionRequired,
        detail: 'Grant Bluetooth & Location permissions to connect FT_38091.',
      );
      return false;
    }

    _listenAdapterState();
    await startScanAndConnect();
    return true;
  }

  /// Requests runtime permissions cleanly across Android 12+, Android <=11, and iOS.
  Future<bool> ensurePermissions() async {
    if (kIsWeb) {
      return false;
    }

    try {
      if (Platform.isAndroid) {
        final statuses = await <Permission>[
          Permission.bluetoothScan,
          Permission.bluetoothConnect,
          Permission.locationWhenInUse,
        ].request();

        final scanOk = statuses[Permission.bluetoothScan]?.isGranted ?? false;
        final connectOk =
            statuses[Permission.bluetoothConnect]?.isGranted ?? false;
        final locationOk =
            statuses[Permission.locationWhenInUse]?.isGranted ?? false;

        // Android 12+ requires bluetoothScan + bluetoothConnect; Android <=11
        // grants legacy bluetooth implicitly and checks locationWhenInUse.
        return (scanOk && connectOk) || locationOk;
      }

      if (Platform.isIOS) {
        final btStatus = await Permission.bluetooth.request();
        return btStatus.isGranted;
      }

      return true;
    } catch (_) {
      return false;
    }
  }

  void _listenAdapterState() {
    _adapterSub ??= FlutterBluePlus.adapterState.listen((state) {
      if (_disposed) return;
      if (state == BluetoothAdapterState.off ||
          state == BluetoothAdapterState.unauthorized) {
        _cancelTimers();
        _setStatus(
          BleConnectionStatus.bluetoothOff,
          detail: 'Enable Bluetooth to connect to FT_38091.',
        );
      } else if (state == BluetoothAdapterState.on &&
          _status == BleConnectionStatus.bluetoothOff &&
          !_manualDisconnect) {
        unawaited(startScanAndConnect());
      }
    });
  }

  /// Scans for devices whose `platformName` contains `FT_38091` and connects.
  Future<void> startScanAndConnect() async {
    if (_disposed || _isConnecting) return;

    _manualDisconnect = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;

    final granted = await ensurePermissions();
    if (!granted) {
      _setStatus(
        BleConnectionStatus.permissionRequired,
        detail: 'Bluetooth permissions are required to scan.',
      );
      return;
    }

    _listenAdapterState();

    try {
      final adapterState = await FlutterBluePlus.adapterState.first;
      if (adapterState != BluetoothAdapterState.on) {
        _setStatus(
          BleConnectionStatus.bluetoothOff,
          detail: 'Turn on Bluetooth to scan for FT_38091.',
        );
        return;
      }

      // Check if an already-connected system device matches FT_38091.
      for (final device in FlutterBluePlus.connectedDevices) {
        if (_matchesTargetDevice(device.platformName)) {
          await _connectToDevice(device);
          return;
        }
      }

      await _scanSub?.cancel();
      _setStatus(
        BleConnectionStatus.scanning,
        detail: 'Looking for $targetDeviceNamePrefix...',
      );

      _scanSub = FlutterBluePlus.scanResults.listen((results) {
        for (final result in results) {
          final pName = result.device.platformName;
          final aName = result.advertisementData.advName;
          if (_matchesTargetDevice(pName) || _matchesTargetDevice(aName)) {
            unawaited(_stopScanAndConnect(result.device));
            break;
          }
        }
      });

      await FlutterBluePlus.startScan(timeout: scanTimeout);

      // If scan completes without finding the watch, return to disconnected unless connected.
      if (!_disposed &&
          _status == BleConnectionStatus.scanning &&
          !_isConnecting) {
        _setStatus(
          BleConnectionStatus.disconnected,
          detail: 'FT_38091 not found nearby. Tap Connect to retry.',
        );
      }
    } catch (e) {
      if (!_disposed) {
        _setStatus(
          BleConnectionStatus.disconnected,
          detail: 'BLE scan error: $e',
        );
      }
    }
  }

  bool _matchesTargetDevice(String name) =>
      name.toUpperCase().contains(targetDeviceNamePrefix);

  Future<void> _stopScanAndConnect(BluetoothDevice device) async {
    if (_isConnecting || _disposed) return;
    await _scanSub?.cancel();
    _scanSub = null;
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}
    await _connectToDevice(device);
  }

  Future<void> _connectToDevice(BluetoothDevice device) async {
    if (_isConnecting || _disposed) return;
    _isConnecting = true;
    _connectedDevice = device;

    _setStatus(
      BleConnectionStatus.connecting,
      detail: 'Pairing GATT service 0x55FF...',
    );

    try {
      await _connectionSub?.cancel();
      _connectionSub = device.connectionState.listen((state) {
        if (_disposed) return;
        if (state == BluetoothConnectionState.disconnected &&
            !_isConnecting) {
          _handleUnexpectedDisconnect();
        }
      });

      await device.connect(
        timeout: const Duration(seconds: 15),
        autoConnect: false,
      );

      final services = await device.discoverServices();
      BluetoothService? targetService;
      for (final service in services) {
        if (_uuidMatches(service.uuid, serviceUuid, shortHex: '55ff')) {
          targetService = service;
          break;
        }
      }

      if (targetService == null) {
        throw StateError('Service 0x55FF not found on ${device.platformName}');
      }

      _writeChar = null;
      _notifyChar = null;
      for (final char in targetService.characteristics) {
        if (_uuidMatches(char.uuid, writeCharacteristicUuid, shortHex: '33f1')) {
          _writeChar = char;
        } else if (_uuidMatches(
            char.uuid, notifyCharacteristicUuid, shortHex: '33f2')) {
          _notifyChar = char;
        }
      }

      if (_writeChar == null || _notifyChar == null) {
        throw StateError('Required characteristics 0x33F1/0x33F2 missing.');
      }

      // 1. Subscribe to notifications on 0x33F2.
      await _notifySub?.cancel();
      await _notifyChar!.setNotifyValue(true);
      _notifySub = _notifyChar!.onValueReceived.listen(_handleNotificationBytes);

      // 2. Write handshake: 33 02 00 00 04 d2
      await _writeCommand(handshakeKeepAliveCmd);
      await Future<void>.delayed(const Duration(milliseconds: 120));

      // 3. Enable 1-minute auto-stress monitoring: 44 03 01 00 01
      await _writeCommand(enableAutoStressCmd);

      // 4. Start 15-second periodic keep-alive + stress log poll timer.
      _startKeepAliveTimer();

      _reconnectAttempts = 0;
      _setStatus(
        BleConnectionStatus.connected,
        detail: 'Streaming telemetry (${device.platformName})',
      );
    } catch (e) {
      await _cleanupGattSession();
      if (!_manualDisconnect && !_disposed) {
        _scheduleReconnect(reason: 'Connection failed: $e');
      } else if (!_disposed) {
        _setStatus(BleConnectionStatus.disconnected, detail: '$e');
      }
    } finally {
      _isConnecting = false;
    }
  }

  bool _uuidMatches(Guid actual, Guid expected, {required String shortHex}) {
    if (actual == expected) return true;
    final norm = actual.str128.toLowerCase();
    return norm.startsWith('0000$shortHex-') || norm == shortHex;
  }

  Future<void> _writeCommand(List<int> bytes) async {
    final writeChar = _writeChar;
    if (writeChar == null) return;
    final useWithoutResponse = writeChar.properties.writeWithoutResponse &&
        !writeChar.properties.write;
    await writeChar.write(bytes, withoutResponse: useWithoutResponse);
  }

  void _startKeepAliveTimer() {
    _keepAliveTimer?.cancel();
    _keepAliveTimer = Timer.periodic(keepAliveInterval, (_) {
      unawaited(_sendPeriodicPoll());
    });
  }

  Future<void> _sendPeriodicPoll() async {
    if (_disposed || _status != BleConnectionStatus.connected) return;
    try {
      await _writeCommand(handshakeKeepAliveCmd);
      await Future<void>.delayed(const Duration(milliseconds: 120));
      if (_status == BleConnectionStatus.connected) {
        await _writeCommand(stressPollCmd);
      }
    } catch (_) {
      // Disconnection listener or next poll handles recovery.
    }
  }

  void _handleNotificationBytes(List<int> data) {
    if (_disposed) return;
    final update = WatchPacketParser.parse(data);
    if (!update.hasAnyField) return;

    _readings = _readings.copyWith(
      heartRate: update.heartRate,
      spo2: update.spo2,
      lastSpo2Timestamp: update.spo2Timestamp,
      watchStress: update.watchStress,
      battery: update.battery,
      updatedAt: DateTime.now(),
    );

    _onReadingsUpdated?.call(_readings);
    notifyListeners();
  }

  void _handleUnexpectedDisconnect() {
    if (_disposed) return;
    unawaited(_cleanupGattSession());
    if (_manualDisconnect) {
      _setStatus(BleConnectionStatus.disconnected, detail: 'Disconnected');
      return;
    }
    _scheduleReconnect(reason: 'Watch disconnected; reconnecting...');
  }

  void _scheduleReconnect({required String reason}) {
    if (_disposed || _manualDisconnect) return;
    _reconnectTimer?.cancel();

    final backoffSeconds = (2 << _reconnectAttempts).clamp(2, 16);
    _reconnectAttempts = (_reconnectAttempts + 1).clamp(0, 4);

    _setStatus(
      BleConnectionStatus.reconnecting,
      detail: '$reason (retry in ${backoffSeconds}s)',
    );

    _reconnectTimer = Timer(Duration(seconds: backoffSeconds), () {
      if (_disposed || _manualDisconnect) return;
      final device = _connectedDevice;
      if (device != null) {
        unawaited(_connectToDevice(device));
      } else {
        unawaited(startScanAndConnect());
      }
    });
  }

  /// Disconnects cleanly and suppresses auto-reconnect until user reconnects.
  Future<void> disconnect() async {
    _manualDisconnect = true;
    _cancelTimers();
    await _scanSub?.cancel();
    _scanSub = null;
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}
    await _cleanupGattSession();
    if (!_disposed) {
      _setStatus(BleConnectionStatus.disconnected, detail: 'Disconnected');
    }
  }

  Future<void> _cleanupGattSession() async {
    _keepAliveTimer?.cancel();
    _keepAliveTimer = null;
    await _notifySub?.cancel();
    _notifySub = null;
    try {
      await _notifyChar?.setNotifyValue(false);
    } catch (_) {}
    _notifyChar = null;
    _writeChar = null;
    await _connectionSub?.cancel();
    _connectionSub = null;
    try {
      await _connectedDevice?.disconnect();
    } catch (_) {}
  }

  void _cancelTimers() {
    _keepAliveTimer?.cancel();
    _keepAliveTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  void _setStatus(BleConnectionStatus next, {String? detail}) {
    _status = next;
    _statusDetail = detail;
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _manualDisconnect = true;
    _cancelTimers();
    unawaited(_scanSub?.cancel());
    unawaited(_adapterSub?.cancel());
    unawaited(_cleanupGattSession());
    super.dispose();
  }
}
