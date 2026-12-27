<div align="center">

<img src="assets/icon/orbit-icon-1024.png" alt="ORBIT Icon" width="120" />

# ORBIT

<p>
  <a href="README.md"><img src="https://img.shields.io/badge/Bahasa_Indonesia-2A2A2A?style=for-the-badge" alt="Bahasa Indonesia" /></a>
  <img src="https://img.shields.io/badge/English-FF5A4E?style=for-the-badge" alt="English" />
</p>

An Android alarm, stopwatch, and timer app built with Flutter featuring precise system scheduling, custom audio per alarm, and language & theme controls.

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.10+-0175C2?logo=dart&logoColor=white)
![Kotlin](https://img.shields.io/badge/Android-Kotlin-7F52FF?logo=kotlin&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)

</div>

---

## Overview

**ORBIT** is designed as a lightweight, fast-to-read daily time-management app that stays reliable even when the app is closed or offline. Alarms are scheduled directly through Android's `AlarmManager`, while the Stopwatch and Timer keep running in the background using device wall-clock timestamps.

## Tech Stack

- **Framework:** Flutter & Dart
- **Native Android:** Kotlin (`MethodChannel` & `EventChannel` for audio file picking, alarm-stream playback, lockscreen controls, and accelerometer sensor)
- **Scheduling & Notifications:** `flutter_local_notifications`, `flutter_timezone`, `timezone`
- **Local Storage:** `shared_preferences`
- **Vector Assets:** `flutter_svg` + custom 3D canvas painting

## Key Features

- **Exact & Offline Alarms:** Uses Android `AlarmClock` scheduling so alarms ring right on time even when the app is closed, the screen is locked, or the device has no internet connection, with automatic rescheduling after reboot.
- **Flexible Repeat & Snooze:** One-time or custom weekday repeats (`Mon`–`Sun`), alarm labels up to 20 characters, and `5`, `10`, or `15`-minute snooze options.
- **Custom Sound Per Alarm:** Pick a built-in tone or choose an audio file directly from device storage with live sound preview before saving.
- **Lockscreen Alarm Screen:** High-priority full-screen intent notifications with **Snooze** and **Dismiss** actions directly from the notification or full-screen ringing view.
- **Persistent Stopwatch:** Centisecond-precision count-up with lap (`Flag`) recording and trigger notifications that keep running across menu switches or app minimizes.
- **Timer with Shortcuts & Alerts:** Countdown with `1m`, `5m`, and `10m` shortcuts, minute stepper, alarm sound alert, and push notification on completion.
- **Language & Appearance:** Full Indonesian and English support, plus **Dark**, **Light**, and **System** theme modes persisted locally.

## APK Installation Guide (Android)

Download the APK matching your Android device architecture:

| APK Variant | Architecture | Best For |
|---|---|---|
| `ORBIT-arm64-v8a-release.apk` | **ARMv8 (64-bit)** | **Recommended** for almost all modern Android phones released from 2017 onward. |
| `ORBIT-armeabi-v7a-release.apk` | **ARMv7 (32-bit)** | Older or entry-level Android phones still running a 32-bit system. |
| `ORBIT-x86_64-release.apk` | **x86_64 (64-bit)** | Android emulators on PC/Laptop, x86_64 tablets, or Chromebooks. |
| `ORBIT-universal-release.apk` | **Universal** | Contains all architectures; choose this if you are unsure of your device's CPU. |

### Android Permissions Note

On first launch, ORBIT requests **Notifications**, **Exact Alarms**, **Full-Screen Intent**, and **Audio Access** permissions so alarms, timers, and the custom sound picker work properly. On devices with aggressive battery optimization, allow ORBIT to run in the background in your device's battery settings.

## Running from Source

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```
