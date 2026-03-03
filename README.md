# EyeGrill

A custom, open-source replacement app for the original **GrillEye GE0001 BLE BBQ Thermometer**, built with Flutter.

**Note:** This application was created by reverse-engineering the BLE protocol of the GrillEye GE0001. So far, it has **only been tested on an Android emulator**. If you try it on real hardware, let me know if it works!

## Features

- **BLE Connectivity:** Discovers and connects to the GrillEye GE0001 via Bluetooth Low Energy.
- **Background Monitoring:** Keeps track of temperatures in the background using a background service, ensuring you don't miss important alerts when the app is closed.
- **Alarms & Notifications:** Triggers local audible alarms and push notifications when target temperatures are reached.
- **Temperature Graphing:** Visualizes your temperature bounds over time using real-time charts.

## Technologies

- **Framework:** [Flutter](https://flutter.dev)
- **State Management:** Provider
- **Bluetooth:** `flutter_blue_plus`
- **Charts:** `fl_chart`
- **Background Tasks:** `flutter_background_service`
- **Notifications:** `flutter_local_notifications` & `alarm`

## Getting Started

1. Ensure you have the [Flutter SDK](https://docs.flutter.dev/get-started/install) installed.
2. Clone this repository.
3. Run `flutter pub get` to fetch dependencies.
4. Run the app on your preferred emulator or device:
   ```bash
   flutter run
   ```

## Disclaimer

This project is not affiliated with, endorsed by, or sponsored by GrillEye or G&C LTD. It is a community-driven project intended for educational and personal use.
