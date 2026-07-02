import 'dart:async';
import 'package:ble_teleop/ble_scanner_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_joystick/flutter_joystick.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'terminal_dialog.dart';
import 'macro_editor_dialog.dart';
import 'package:window_manager/window_manager.dart';
import 'dart:io' show Platform;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Windows'ta pencere boyutunu 16:9 oranında ayarla
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await windowManager.ensureInitialized();
    await _setWindowSize();
  }

  runApp(const MyApp());
}

Future<void> _setWindowSize() async {
  // 16:9 oranında pencere boyutu (1280x720)
  const double width = 405;
  const double height = 720;

  WindowOptions windowOptions = const WindowOptions(
    size: Size(width, height),
    center: true,
    backgroundColor: Colors.transparent,
    skipTaskbar: false,
    titleBarStyle: TitleBarStyle.normal,
  );

  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ble Teleop',
      theme: ThemeData(
        // This is the theme of your application.
        //
        // TRY THIS: Try running your application with "flutter run". You'll see
        // the application has a purple toolbar. Then, without quitting the app,
        // try changing the seedColor in the colorScheme below to Colors.green
        // and then invoke "hot reload" (save your changes or press the "hot
        // reload" button in a Flutter-supported IDE, or press "r" if you used
        // the command line to start the app).
        //
        // Notice that the counter didn't reset back to zero; the application
        // state is not lost during the reload. To reset the state, use hot
        // restart instead.
        //
        // This works for code too, not just values: Most code changes can be
        // tested with just a hot reload.
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const MyHomePage(title: 'Ble Teleop'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});
  final String title;
  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  bool _isSingleJoystick = true; // Joystick modu seçimi

  String get _leftDirection {
    if (_leftX > 0.2) return 'Sağ';
    if (_leftX < -0.2) return 'Sol';
    return 'Duruyor';
  }

  String get _rightDirection {
    if (_rightY > 0.2) return 'İleri';
    if (_rightY < -0.2) return 'Geri';
    return 'Duruyor';
  }

  String get _leftDirectionInfo {
    if (_leftDirection == "Duruyor") return '← Sol - Sağ →';
    return '';
  }

  String get _rightDirectionInfo {
    if (_rightDirection == "Duruyor") return '↑ İleri - Geri ↓';
    return '';
  }

  String get _singleDirection {
    String horizontal = '';
    String vertical = '';

    if (_leftX > 0.2) {
      horizontal = 'Sağ';
    } else if (_leftX < -0.2) {
      horizontal = 'Sol';
    }

    if (_rightY > 0.2) {
      vertical = 'İleri';
    } else if (_rightY < -0.2) {
      vertical = 'Geri';
    }

    if (horizontal.isNotEmpty && vertical.isNotEmpty) {
      return '$vertical-$horizontal';
    } else if (horizontal.isNotEmpty) {
      return horizontal;
    } else if (vertical.isNotEmpty) {
      return vertical;
    } else {
      return 'Duruyor';
    }
  }

  double _leftX = 0.0;
  double _rightY = 0.0;
  String _bleStatus = 'Bağlı Değil';
  String _lastSent = '';
  StreamSubscription<BluetoothAdapterState>? _adapterStateSubscription;
  BluetoothDevice? _connectedDevice;
  BluetoothCharacteristic? _writeCharacteristic;
  StreamSubscription<BluetoothConnectionState>? _connectionStateSubscription;

  // Düzenlenebilir makrolar
  List<Map<String, String>> _macros = [
    {'name': 'İleri Max', 'command': 'F10'},
    {'name': 'Geri Orta', 'command': 'B5'},
    {'name': 'Sol Yavaş', 'command': 'L3'},
    {'name': 'Sağ Yavaş', 'command': 'R3'},
    {'name': 'DUR', 'command': 'S0'},
  ];

  @override
  void initState() {
    super.initState();
    _adapterStateSubscription = FlutterBluePlus.adapterState.listen((state) {
      if (mounted) {
        setState(() {
          if (state != BluetoothAdapterState.on) {
            _bleStatus = 'Bluetooth kapalı!';
            _connectedDevice = null;
            _writeCharacteristic = null;
          } else {
            // If bluetooth is on but we are not connected, show "Not Connected"
            if (_connectedDevice == null) {
              _bleStatus = 'Bağlı Değil';
            }
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _adapterStateSubscription?.cancel();
    _connectionStateSubscription?.cancel();
    super.dispose();
  }

  Future<void> _navigateToScanner() async {
    final device = await Navigator.push<BluetoothDevice>(
      context,
      MaterialPageRoute(builder: (context) => const BleScannerPage()),
    );

    if (device != null && mounted) {
      _connectToDevice(device);
    }
  }

  void _connectToDevice(BluetoothDevice device) {
    _connectionStateSubscription?.cancel();
    _connectionStateSubscription = device.connectionState.listen((state) async {
      if (mounted) {
        setState(() {
          _connectedDevice = device;
          if (state == BluetoothConnectionState.connected) {
            _bleStatus = 'Bağlandı: ${device.platformName}';
            _discoverServices(device);
          } else {
            _bleStatus = 'Bağlantı Kesildi';
            _connectedDevice = null;
            _writeCharacteristic = null;
          }
        });
      }
    });
  }

  Future<void> _discoverServices(BluetoothDevice device) async {
    try {
      List<BluetoothService> services = await device.discoverServices();

      // Look specifically for UART service and RX characteristic
      const String uartServiceUuid = "6e400001-b5a3-f393-e0a9-e50e24dcca9e";
      const String rxCharacteristicUuid =
          "6e400002-b5a3-f393-e0a9-e50e24dcca9e";

      for (var service in services) {
        if (service.uuid.toString().toLowerCase() ==
            uartServiceUuid.toLowerCase()) {
          for (var characteristic in service.characteristics) {
            if (characteristic.uuid.toString().toLowerCase() ==
                rxCharacteristicUuid.toLowerCase()) {
              if (mounted) {
                setState(() {
                  _writeCharacteristic = characteristic;
                  _bleStatus = 'Bağlandı: ${device.platformName} (UART Hazır)';
                });
              }
              return;
            }
          }
        }
      }

      // Fallback: find any writable characteristic
      for (var service in services) {
        for (var characteristic in service.characteristics) {
          if (characteristic.properties.write) {
            if (mounted) {
              setState(() {
                _writeCharacteristic = characteristic;
                _bleStatus = 'Bağlandı: ${device.platformName} (Genel Write)';
              });
            }
            return;
          }
        }
      }

      // If no writable characteristic is found
      setState(() {
        _bleStatus = 'Yazma özelliği bulunamadı';
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _bleStatus = 'Servis bulma hatası: $e';
        });
      }
    }
  }

  void _onLeftJoystick(double x, double y) {
    setState(() {
      _leftX = x; // Düzeltme: Sol joystick yatay (x) eksenini kontrol eder
      if (_isSingleJoystick) {
        _rightY = -y; // Tek joystick modunda Y değerini de al
      }
    });
    _sendCombinedBleData();
  }

  void _onRightJoystick(double x, double y) {
    setState(() {
      _rightY = -y;
    });
    _sendCombinedBleData();
  }

  void _onSingleJoystick(double x, double y) {
    setState(() {
      _leftX = x;
      _rightY = -y;
    });
    _sendCombinedBleData();
  }

  void _sendCombinedBleData() async {
    if (_writeCharacteristic == null) {
      // Not connected or no writable characteristic found
      return;
    }

    // Convert joystick values to commands with intensity
    String command = 'S'; // Default stop command
    int intensity = 0; // Default intensity (0 = stop)

    if (_isSingleJoystick) {
      // Single joystick mode - prioritize movement over turning
      if (_rightY > 0.1) {
        command = 'F'; // Forward
        intensity = (_rightY * 10).round().clamp(1, 10);
      } else if (_rightY < -0.1) {
        command = 'B'; // Backward
        intensity = (_rightY.abs() * 10).round().clamp(1, 10);
      } else if (_leftX > 0.1) {
        command = 'R'; // Right turn
        intensity = (_leftX * 10).round().clamp(1, 10);
      } else if (_leftX < -0.1) {
        command = 'L'; // Left turn
        intensity = (_leftX.abs() * 10).round().clamp(1, 10);
      }
    } else {
      // Dual joystick mode
      bool moving = false;

      // Check movement (right joystick)
      if (_rightY > 0.1) {
        command = 'F'; // Forward
        intensity = (_rightY * 10).round().clamp(1, 10);
        moving = true;
      } else if (_rightY < -0.1) {
        command = 'B'; // Backward
        intensity = (_rightY.abs() * 10).round().clamp(1, 10);
        moving = true;
      }

      // Check turning (left joystick) - only if not moving
      if (!moving) {
        if (_leftX > 0.1) {
          command = 'R'; // Right turn
          intensity = (_leftX * 10).round().clamp(1, 10);
        } else if (_leftX < -0.1) {
          command = 'L'; // Left turn
          intensity = (_leftX.abs() * 10).round().clamp(1, 10);
        }
      }
    }

    try {
      // Send 2 bytes: command letter + intensity value
      List<int> data = [command.codeUnitAt(0), intensity];
      await _writeCharacteristic!.write(data);
      if (mounted) {
        setState(() {
          _lastSent = '$command:$intensity';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _bleStatus = 'Veri gönderme hatası: $e';
        });
      }
    }
  }

  String _getCommandDescription(String command) {
    // Parse command format "LETTER:INTENSITY"
    if (command.contains(':')) {
      List<String> parts = command.split(':');
      String letter = parts[0];
      String intensity = parts[1];

      String action = '';
      switch (letter) {
        case 'F':
          action = 'İleri Hareket';
          break;
        case 'B':
          action = 'Geri Hareket';
          break;
        case 'L':
          action = 'Sola Dönüş';
          break;
        case 'R':
          action = 'Sağa Dönüş';
          break;
        case 'S':
          action = 'Dur';
          break;
        default:
          action = 'Bilinmeyen';
      }

      if (letter == 'S') {
        return action;
      } else {
        return '$action (Güç: $intensity/10)';
      }
    }

    // Fallback for old format
    switch (command) {
      case 'F':
        return 'İleri Hareket';
      case 'B':
        return 'Geri Hareket';
      case 'L':
        return 'Sola Dönüş';
      case 'R':
        return 'Sağa Dönüş';
      case 'S':
        return 'Dur';
      default:
        return 'Bilinmeyen';
    }
  }

  void _handleMenuSelection(String value) {
    switch (value) {
      case 'disconnect':
        _disconnectDevice();
        break;
      case 'settings':
        _showSettingsDialog();
        break;
      case 'terminal':
        _showTerminalDialog();
        break;
      case 'about':
        _showAboutDialog();
        break;
    }
  }

  void _disconnectDevice() async {
    if (_connectedDevice != null) {
      try {
        await _connectedDevice!.disconnect();
        if (mounted) {
          setState(() {
            _connectedDevice = null;
            _writeCharacteristic = null;
            _bleStatus = 'Bağlı Değil';
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cihaz bağlantısı kesildi')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Bağlantı kesme hatası: $e')));
        }
      }
    }
  }

  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Ayarlar'),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.gamepad),
                title: Text('Joystick Hassasiyeti'),
                subtitle: Text('Şu anda: Normal'),
              ),
              ListTile(
                leading: Icon(Icons.speed),
                title: Text('Maksimum Hız'),
                subtitle: Text('Şu anda: 10/10'),
              ),
            ],
          ),
          actions: [
            TextButton(
              child: const Text('Tamam'),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
  }

  void _showTerminalDialog() {
    showTerminalDialog(
      context: context,
      macros: _macros,
      sendTerminalCommand:
          (String cmd, StateSetter setDialogState, List<String> history) async {
            await _sendTerminalCommand(cmd, setDialogState, history);
          },
      openMacroEditor: _showMacroEditDialog,
    );
  }

  Future<void> _sendTerminalCommand(
    String command,
    StateSetter setDialogState,
    List<String> history,
  ) async {
    if (_writeCharacteristic == null) {
      setDialogState(() {
        history.add('HATA: Bağlı cihaz yok!');
      });
      return;
    }

    // Parse command (örn: F10, B5, L3)
    if (command.length >= 2) {
      String letter = command[0].toUpperCase();
      String intensityStr = command.substring(1);

      try {
        int intensity = int.parse(intensityStr).clamp(0, 10);

        if (['F', 'B', 'L', 'R', 'S'].contains(letter)) {
          List<int> data = [letter.codeUnitAt(0), intensity];
          await _writeCharacteristic!.write(data);

          setDialogState(() {
            history.add('> $command');
            history.add('✓ Gönderildi: $letter komutu, güç: $intensity');
          });

          // Ana ekranı da güncelle - mounted kontrolü ile
          if (mounted) {
            setState(() {
              _lastSent = '$letter:$intensity';
            });
          }
        } else {
          setDialogState(() {
            history.add('> $command');
            history.add('✗ HATA: Geçersiz komut! (F/B/L/R/S kullanın)');
          });
        }
      } catch (e) {
        setDialogState(() {
          history.add('> $command');
          history.add('✗ HATA: Geçersiz güç değeri! (0-10 arası sayı)');
        });
      }
    } else {
      setDialogState(() {
        history.add('> $command');
        history.add('✗ HATA: Komut çok kısa! (örn: F10)');
      });
    }
  }

  void _showMacroEditDialog() {
    showMacroEditorDialog(
      context: context,
      macros: _macros,
      onSaved: () {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Makrolar kaydedildi!'),
            duration: Duration(seconds: 2),
          ),
        );
      },
    );
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('BLE Teleop'),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Bluetooth Low Energy Robot Kontrolü'),
              SizedBox(height: 8),
              Text('Özellikler:'),
              Text('• Tek ve çift joystick modu'),
              Text('• Hassas güç kontrolü (1-10)'),
              Text('• UART protokol desteği'),
              Text('• Gerçek zamanlı komut gönderimi'),
              SizedBox(height: 8),
              Text('Komutlar: F/B/L/R/S + Güç değeri'),
            ],
          ),
          actions: [
            TextButton(
              child: const Text('Tamam'),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    // Tek joystick için boyutlandırma
    final singleJoystickSize = screenWidth * 0.85;
    final singleJoystickHeight = screenHeight * 0.6;
    // Çift joystick için her birinin kaplayacağı alan
    final dualJoystickWidth = screenWidth / 2;
    final dualJoystickHeight = screenHeight * 0.4; // Ekranın alt %40'ı
    final bottomMargin = screenHeight * 0.15;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(widget.title),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(
              Icons.menu,
              size: 32, // Büyük ikon boyutu
            ),
            iconSize: 32,
            onSelected: _handleMenuSelection,
            itemBuilder: (BuildContext context) {
              return [
                const PopupMenuItem<String>(
                  value: 'disconnect',
                  child: Row(
                    children: [
                      Icon(Icons.bluetooth_disabled),
                      SizedBox(width: 8),
                      Text('Bağlantıyı Kes'),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'settings',
                  child: Row(
                    children: [
                      Icon(Icons.settings),
                      SizedBox(width: 8),
                      Text('Ayarlar'),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'terminal',
                  child: Row(
                    children: [
                      Icon(Icons.terminal),
                      SizedBox(width: 8),
                      Text('Terminal'),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'about',
                  child: Row(
                    children: [
                      Icon(Icons.info),
                      SizedBox(width: 8),
                      Text('Hakkında'),
                    ],
                  ),
                ),
              ];
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned(
            top: 20,
            left: 0,
            right: 0,
            child: Column(
              children: [
                Text(
                  _bleStatus,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: _navigateToScanner,
                  child: const Text('Cihaz Tara ve Bağlan'),
                ),
                const SizedBox(height: 8),
                // Joystick modu seçimi
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Joystick Modu: '),
                    Switch(
                      value: _isSingleJoystick,
                      onChanged: (value) {
                        setState(() {
                          _isSingleJoystick = value;
                          // Değerler sıfırlansın
                          _leftX = 0.0;
                          _rightY = 0.0;
                        });
                      },
                    ),
                    Text(_isSingleJoystick ? 'Tek (4 Yön)' : 'Çift (Ayrı)'),
                  ],
                ),
                const SizedBox(height: 8),
                if (_isSingleJoystick) ...[
                  Text('Joystick: $_singleDirection'),
                  Text('X (Sağ-Sol): ${_leftX.toStringAsFixed(2)}'),
                  Text('Y (İleri-Geri): ${_rightY.toStringAsFixed(2)}'),
                ] else ...[
                  Text('Sol Joystick (Sağ-Sol): ${_leftX.toStringAsFixed(2)}'),
                  Text(
                    'Sağ Joystick (İleri-Geri): ${_rightY.toStringAsFixed(2)}',
                  ),
                ],
                Text('Son Gönderilen: $_lastSent'),
                if (_lastSent.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Komut: ${_getCommandDescription(_lastSent)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.blue,
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Joystick'ler
          if (_isSingleJoystick) ...[
            // Tek joystick - ekranın altında ortalanmış
            Positioned(
              left: (screenWidth - singleJoystickSize) / 2,
              bottom: bottomMargin,
              child: SizedBox(
                width: singleJoystickSize,
                height: singleJoystickHeight,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      'Yön: $_singleDirection',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        // Algılama bölgesi arkaplanı
                        Container(
                          width: singleJoystickSize * 0.8,
                          height: singleJoystickSize * 0.8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.purple.withAlpha(
                              26,
                            ), // withOpacity(0.1)
                            border: Border.all(
                              color: Colors.purple.withAlpha(
                                77,
                              ), // withOpacity(0.3)
                              width: 2,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: singleJoystickSize * 0.6,
                          height: singleJoystickSize * 0.6,
                          child: Joystick(
                            mode: JoystickMode.all,
                            listener: (details) =>
                                _onSingleJoystick(details.x, details.y),
                            base: CircleAvatar(
                              radius: singleJoystickSize * 0.75,
                              backgroundColor: Colors.blueGrey,
                            ),
                            stick: CircleAvatar(
                              radius: singleJoystickSize * 0.125,
                              backgroundColor: Colors.purple,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
          ] else ...[
            // Sol alt joystick - Ekranın sol alt yarısını kaplar
            Positioned(
              left: 0,
              bottom: bottomMargin,
              child: SizedBox(
                width: dualJoystickWidth,
                height: dualJoystickHeight,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Joystick(
                      mode: JoystickMode.horizontal, // Düzeltme: Yatay mod
                      listener: (details) =>
                          _onLeftJoystick(details.x, details.y),
                      base: Align(
                        alignment: Alignment.center,
                        child: Container(
                          width: dualJoystickWidth * 0.8,
                          height: dualJoystickWidth * 0.8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.blue.withAlpha(
                              26,
                            ), // withOpacity(0.1)
                            border: Border.all(
                              color: Colors.blue.withAlpha(
                                77,
                              ), // withOpacity(0.3)
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                      stick: CircleAvatar(
                        radius: dualJoystickWidth * 0.15,
                        backgroundColor: Colors.blue,
                      ),
                    ),
                    Positioned(
                      top: dualJoystickHeight * 0.0,
                      child: Text(
                        _leftDirectionInfo,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                    Positioned(
                      top: dualJoystickHeight * 0.1,
                      child: Text(
                        'Yön: $_leftDirection',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Sağ alt joystick - Ekranın sağ alt yarısını kaplar
            Positioned(
              right: 0, // Düzeltme: 0.1 yerine 0
              bottom: bottomMargin,
              child: SizedBox(
                width: dualJoystickWidth,
                height: dualJoystickHeight,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Joystick(
                      mode: JoystickMode.vertical,
                      listener: (details) =>
                          _onRightJoystick(details.x, details.y),
                      base: Align(
                        alignment: Alignment.center,
                        child: Container(
                          width: dualJoystickWidth * 0.8,
                          height: dualJoystickWidth * 0.8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.red.withAlpha(26), // withOpacity(0.1)
                            border: Border.all(
                              color: Colors.red.withAlpha(
                                77,
                              ), // withOpacity(0.3)
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                      stick: CircleAvatar(
                        radius: dualJoystickWidth * 0.15,
                        backgroundColor: Colors.red,
                      ),
                    ),
                    Positioned(
                      top: dualJoystickHeight * 0.0,
                      child: Text(
                        _rightDirectionInfo,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                    Positioned(
                      top: dualJoystickHeight * 0.1,
                      child: Text(
                        'Yön: $_rightDirection',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
