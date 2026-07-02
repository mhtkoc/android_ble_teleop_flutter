import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

class BleScannerPage extends StatefulWidget {
  const BleScannerPage({super.key});

  @override
  State<BleScannerPage> createState() => _BleScannerPageState();
}

class _BleScannerPageState extends State<BleScannerPage> {
  List<ScanResult> _scanResults = [];
  List<BluetoothDevice> _bondedDevices = [];
  bool _isScanning = false;
  StreamSubscription<List<ScanResult>>? _scanResultsSubscription;
  StreamSubscription<bool>? _isScanningSubscription;

  @override
  void initState() {
    super.initState();
    _initBluetooth();
  }

  @override
  void dispose() {
    _scanResultsSubscription?.cancel();
    _isScanningSubscription?.cancel();
    FlutterBluePlus.stopScan();
    super.dispose();
  }

  Future<void> _initBluetooth() async {
    // Listen to scan results
    _scanResultsSubscription = FlutterBluePlus.scanResults.listen(
      (results) {
        if (mounted) {
          // Sort by RSSI, do not filter
          results.sort((a, b) => b.rssi.compareTo(a.rssi));
          setState(() {
            _scanResults = results;
          });
        }
      },
      onError: (e) {
        _showErrorSnackbar(e);
      },
    );

    // Listen to scanning state
    _isScanningSubscription = FlutterBluePlus.isScanning.listen((state) {
      if (mounted) {
        setState(() {
          _isScanning = state;
        });
      }
    });

    // Request permissions
    if (await Permission.bluetoothScan.request().isGranted &&
        await Permission.bluetoothConnect.request().isGranted) {
      _loadBondedDevices();
      _startScan();
    } else {
      _showErrorSnackbar("Bluetooth permissions not granted");
    }
  }

  void _showErrorSnackbar(dynamic e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
    );
  }

  Future<void> _loadBondedDevices() async {
    try {
      List<BluetoothDevice> bonded = await FlutterBluePlus.bondedDevices;
      if (mounted) {
        setState(() {
          _bondedDevices = bonded;
        });
      }
    } catch (e) {
      _showErrorSnackbar('Eşleşmiş cihazlar alınamadı: $e');
    }
  }

  Future<void> _startScan() async {
    try {
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 15));
    } catch (e) {
      _showErrorSnackbar(e);
    }
  }

  Future<void> _connectToDevice(BluetoothDevice device) async {
    await FlutterBluePlus.stopScan();
    try {
      await device.connect(timeout: const Duration(seconds: 10));
      // Return the connected device to the previous screen
      if (mounted) {
        Navigator.pop(context, device);
      }
    } on PlatformException catch (e) {
      if (e.code != 'already_connected') {
        _showErrorSnackbar('Connection failed: ${e.message}');
      } else {
        if (mounted) {
          Navigator.pop(context, device);
        }
      }
    } catch (e) {
      _showErrorSnackbar('Connection failed: $e');
    }
  }

  Widget _buildDeviceList() {
    // Combine scan results and bonded devices
    List<Widget> deviceWidgets = [];

    // Add autobot-teleop devices first (priority)
    for (var result in _scanResults) {
      if (result.device.platformName.toLowerCase().contains('autobot-teleop')) {
        deviceWidgets.add(
          Card(
            color: Colors.green.shade50,
            child: ListTile(
              title: Text(
                result.device.platformName,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text('${result.device.remoteId} - Hedef Cihaz! 🎯'),
              leading: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.precision_manufacturing, color: Colors.green),
                  Text('${result.rssi}', style: TextStyle(fontSize: 10)),
                ],
              ),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                child: const Text(
                  'Bağlan',
                  style: TextStyle(color: Colors.white),
                ),
                onPressed: () => _connectToDevice(result.device),
              ),
            ),
          ),
        );
      }
    }

    // Add bonded devices
    for (var device in _bondedDevices) {
      // Skip if it's already added as autobot-teleop
      bool isAutobot = device.platformName.toLowerCase().contains(
        'autobot-teleop',
      );
      if (!isAutobot) {
        deviceWidgets.add(
          ListTile(
            title: Text(
              device.platformName.isEmpty
                  ? '(unknown device)'
                  : device.platformName,
            ),
            subtitle: Text('${device.remoteId} - Eşleşmiş'),
            leading: const Icon(Icons.bluetooth_connected, color: Colors.green),
            trailing: TextButton(
              child: const Text('Connect'),
              onPressed: () => _connectToDevice(device),
            ),
          ),
        );
      }
    }

    // Add other scan results
    for (var result in _scanResults) {
      // Don't add if already in bonded devices or if it's autobot-teleop (already added)
      bool alreadyBonded = _bondedDevices.any(
        (bonded) => bonded.remoteId == result.device.remoteId,
      );
      bool isAutobot = result.device.platformName.toLowerCase().contains(
        'autobot-teleop',
      );

      if (!alreadyBonded && !isAutobot) {
        deviceWidgets.add(
          ListTile(
            title: Text(
              result.device.platformName.isEmpty
                  ? '(unknown device)'
                  : result.device.platformName,
            ),
            subtitle: Text('${result.device.remoteId} - Kullanılabilir'),
            leading: Text('${result.rssi}'),
            trailing: TextButton(
              child: const Text('Connect'),
              onPressed: () => _connectToDevice(result.device),
            ),
          ),
        );
      }
    }

    return ListView(children: deviceWidgets);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan for Devices'),
        actions: [
          if (_isScanning)
            const Padding(
              padding: EdgeInsets.only(right: 18.0),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(onRefresh: _startScan, child: _buildDeviceList()),
      floatingActionButton: FloatingActionButton(
        onPressed: _startScan,
        child: const Icon(Icons.refresh),
      ),
    );
  }
}
