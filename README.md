# ble_teleop

A Flutter-based Bluetooth Low Energy (BLE) teleoperation app.

This project provides a small mobile app that scans for BLE devices,
connects to a robot or peripheral, and sends simple teleoperation commands
(e.g., movement or control signals) over BLE characteristics.

## Features

- BLE scanning and device discovery
- Connect / disconnect to BLE peripherals
- Read/write BLE characteristics for teleoperation
- Simple UI for sending movement commands

## Prerequisites

- Flutter SDK (stable)
- Platform toolchains for target platforms (Android/iOS/Windows/macOS)

## Setup

1. Install Flutter: https://flutter.dev/docs/get-started/install
2. From the project root run:

```
flutter pub get
```

3. Run on an emulator or device:

```
flutter run
```

## Usage

- Open the app, allow Bluetooth/location permissions if requested.
- Use the scanner to find a BLE peripheral and connect.
- Use the teleop UI to send commands; consult the peripheral's
  characteristic UUIDs if you need to adapt payloads.

## Development

- Main code is in the `lib/` directory. Start with `lib/main.dart`.
- Add or adjust BLE characteristic UUIDs where needed for your device.

## Contributing

Contributions welcome — open an issue or submit a pull request.

## License

This project is provided as-is. Add a LICENSE file if you want a
specific open-source license.
