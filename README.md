# 365 Dots Live Wallpaper & Productivity Suite

## Application Screenshots

<div align="center">
  <img src="images/WhatsApp%20Image%202026-05-13%20at%209.27.53%20AM.jpeg" width="23%" alt="Screenshot 1" />
  <img src="images/WhatsApp%20Image%202026-05-13%20at%209.27.53%20AM%20(1).jpeg" width="23%" alt="Screenshot 2" />
  <img src="images/WhatsApp%20Image%202026-05-13%20at%209.27.54%20AM.jpeg" width="23%" alt="Screenshot 3" />
  <img src="images/WhatsApp%20Image%202026-05-13%20at%209.27.54%20AM%20(1).jpeg" width="23%" alt="Screenshot 4" />
</div>

**365 Dots** is a premium, minimalist productivity application built with Flutter and supercharged by a highly optimized native Android Live Wallpaper (`WallpaperService`). Designed to keep your core daily focus goals front and center, the app visualizes your entire year at a glance using a 365-day dot matrix directly on your lock screen and home screen. Each dot corresponds to a day of the year, glowing with proportional brightness based on your daily task completion.

---

## Key Features

- **Native Android Live Wallpaper Integration**: Direct hardware-accelerated drawing onto the home screen and lock screen canvases via Android's native `WallpaperService` and `SurfaceHolder`.
- **Dynamic 365-Day Matrix Visualization**: Automatically tracks the current day of the year, calculating daily completion density to map focus intensity directly into clean, persistent visual markers.
- **Interactive Visual Layout Editor**: Includes an intuitive drag-and-drop customization engine to position task containers and progress grids precisely where you want them.
- **Custom Gallery Backgrounds**: Supports loading user-selected wallpaper background images with automatic background downscaling and contrast overlay layers.
- **AuroraDesk Hardware Sync**: Asynchronously pushes your top active daily goal to local network-connected ESP8266/ESP32 AuroraDesk smart displays via HTTP webhooks.
- **Gentle Doze-Safe Reminders**: Uses Android's battery-friendly `AlarmManager` APIs (`setAndAllowWhileIdle`) to schedule automated evening check-ins without draining standby battery.

---

## Tech Stack

- **Frontend Framework**: Flutter 3.10+ / Dart 3.0+
- **Native Android Platform**: Kotlin with Android SDK 34 target
- **State Management**: Provider (`^6.1.5+1`)
- **Persistence**: Shared Preferences (`^2.5.4`) shared seamlessly across Flutter and Native Android layers
- **Local Media Access**: Image Picker (`^1.2.1`) & Path Provider (`^2.1.5`)
- **Hardware Integration**: Custom HTTP REST Client syncing to ESP8266/ESP32 Microcontrollers

---

## Prerequisites

Before starting local development, ensure your workstation has the following installed:

- **Flutter SDK**: Version `3.10.0` or higher
- **Dart SDK**: Version `3.10.0` or higher
- **Android Studio / Android SDK**: API Level 34 installed along with platform tools
- **Java Development Kit (JDK)**: Version 17 (matched with Gradle compile options)
- **Git**: For version control management

---

## Getting Started

Follow these step-by-step instructions to set up the environment and run the application locally.

### 1. Clone the Repository

```bash
git clone https://github.com/ananthakrishnan754/365_dots_flutter.git
cd 365_dots_flutter
```

### 2. Install Flutter Dependencies

Fetch all external packages declared in `pubspec.yaml`:

```bash
flutter pub get
```

### 3. Verify Android Environment Configuration

Ensure that your Android build tools and local SDK paths are recognized correctly by the Flutter CLI:

```bash
flutter doctor
```

### 4. Run the App in Debug Mode

Connect an Android physical device or launch an Android Emulator, then execute:

```bash
flutter run
```

> [!NOTE]  
> Because the application interacts directly with Android's `WallpaperManager` to invoke Live Wallpaper choosers, testing on a physical Android device is highly recommended for full API capability validation.

---

## Architecture

The system utilizes a hybrid state-sharing pattern where the Flutter frontend acts as the control interface and data ingestion engine, while a persistent Android `WallpaperService` renders state directly to the OS launcher canvas.

### Directory Structure

```text
365_dots_flutter/
├── android/
│   └── app/src/main/kotlin/com/dots365/dots365/
│       ├── MainActivity.kt          # FlutterMethodChannel listener & Intent Router
│       ├── DotsWallpaperService.kt  # Native Engine drawing backgrounds, grids, & text
│       └── AlarmReceiver.kt         # BroadcastReceiver triggering native notifications
├── lib/
│   ├── main.dart                    # App bootstrap & Material Dark Theme configuration
│   ├── models/
│   │   └── task.dart                # Core domain representation JSON serialization
│   ├── providers/
│   │   └── task_provider.dart       # Core business logic, storage sync, & HW networking
│   ├── screens/
│   │   ├── home_screen.dart         # Main view displaying clock, layout, and task pills
│   │   └── settings_screen.dart     # Drag-and-drop Visual Editor layout view
│   └── widgets/
│       ├── dots_grid.dart           # Pure Dart canvas matrix implementation
│       └── glass_pill.dart          # Reusable translucent glassmorphism containers
└── assets/                          # Embedded project media resources
```

### Request Lifecycle & Inter-Process Communication

1. **User Action**: The user toggles or adds a task inside Flutter's `HomeScreen`.
2. **State Mutated**: `TaskProvider` computes new matrix dot intensities and updates the internal collection.
3. **Shared Memory Sync**: `SharedPreferences` persists serialized JSON state under specific prefix keys (`flutter.daily_tasks`, `flutter.dot_intensities`, `flutter.task_count`).
4. **Native Trigger**: `TaskProvider` calls `platform.invokeMethod('updateWallpaper')` over the `MethodChannel`.
5. **Broadcast Dispatched**: `MainActivity.kt` catches the method invocation and emits an internal broadcast Intent (`com.dots365.dots365.UPDATE_WALLPAPER`).
6. **Wallpaper Canvas Redrawn**: `DotsWallpaperService` receives the broadcast, reloads storage safely off the main thread, and requests a hardware-accelerated canvas lock to render the new frame.
7. **Hardware Webhook Fired**: Simultaneously, an asynchronous HTTP request pushes the updated task string directly to the configured AuroraDesk IP address.

### Data Storage Model

State is persisted locally using strongly typed primitive structures ensuring seamless read compatibility between Dart and native Kotlin components:

| Storage Key | Layer Owner | Data Structure Description |
| :--- | :--- | :--- |
| `daily_tasks` | Flutter | Complete raw JSON array of daily tasks. |
| `last_opened_day` | Shared | Integer marking the day of the year to automatically clear daily queues at midnight. |
| `pill_position` | Shared | Float (`0.0` - `1.0`) determining vertical layout origin of task containers. |
| `grid_position` | Shared | Float (`0.0` - `1.0`) determining vertical layout origin of the 365 matrix. |
| `dot_intensities` | Shared | Serialized string map representing precomputed dot intensities per day index. |
| `task_count` | Native Access | Integer defining the array count of cached unfinished tasks for native rendering. |
| `task_[i]` | Native Access | String values containing raw plain text of pending task headers. |
| `esp_ip` | Network Sync | Target IP/URL address for custom ESP microcontroller webhooks. |

---

## Environment Variables & Configuration

No sensitive production keys or API keys are required to build the application. Network configurations are managed directly inside the application UI:

- **AuroraDesk Configuration**: Set inside the **Visual Editor** screen. Supports basic IP addresses (e.g., `192.168.1.50`) or fully qualified hostnames. The app automatically prepends HTTP transport protocol layers if omitted.

---

## Available Scripts

| Command | Action Description |
| :--- | :--- |
| `flutter run` | Compile and launch the app locally with hot-reload attached. |
| `flutter clean` | Clear the build cache, delete intermediate compilation artifacts, and reset dependency mappings. |
| `flutter pub get` | Download and verify compatibility of all defined external Dart packages. |
| `flutter test` | Execute unit and widget test suites inside the `/test` directory. |
| `flutter build apk --release` | Generate an optimized, production-ready release binary for side-loading. |

---

## Testing

### Running Tests

Execute local tests to ensure UI components and domain serialization conform to invariants:

```bash
# Run all project test suites
flutter test

# Run tests with detailed log output
flutter test -v
```

### Testing Structure

Test logic should be organized as follows:

```text
test/
├── unit/
│   └── task_test.dart          # Validation of Task models, serialization, and decoding
└── widget/
    └── glass_pill_test.dart    # Verification of tap interactions and render styling
```

---

## Deployment

### Android Production Build

To compile a stand-alone APK optimized for high performance and low battery consumption:

```bash
flutter build apk --release --target-platform android-arm64
```

The output binary will be generated at:
`build/app/outputs/flutter-apk/app-release.apk`

### Setting up the Live Wallpaper

1. Install the built app onto your Android device.
2. Open the application, grant notification permissions if prompted, and configure your task goals.
3. Tap the **Settings** (gear) icon to enter the **Visual Editor**.
4. Adjust the relative positions of the lock screen layout, then press **APPLY** in the top right.
5. Select **Set Wallpaper** from the system prompt to apply the custom native rendering engine directly to your system launcher.

---

## Troubleshooting

### Wallpaper Service Fails to Launch

**Symptom**: Tapping **APPLY** fails to open the Live Wallpaper selection dialog.  
**Resolution**: Certain custom manufacturer launchers (e.g., heavily customized OEM ROMs) restrict third-party direct Intent triggers for live wallpapers. If this occurs, navigate to your device's native **Settings > Wallpaper & style > Live Wallpapers** menu to manually select **365 Dots** from the system list.

### Image Background Doesn't Update

**Symptom**: Picking a large gallery image leaves the wallpaper background pitch black.  
**Resolution**: Native Android `WallpaperService` memory allocation is strictly controlled. The application utilizes downsampling to process `1080x1920` scaled images. Ensure the selected image file is readable and located on primary internal storage rather than highly protected cloud/virtual paths.

### AuroraDesk Fails to Sync

**Symptom**: The physical desk display does not mirror active daily text.  
**Resolution**: Verify that both the mobile device and the ESP module reside on the same local subnet. Confirm that the target IP address is input correctly inside the Visual Editor without extraneous path extensions.

---

## Contributing

Contributions to enhance optimization, expand native custom layouts, or introduce iOS widgets are highly welcomed.

1. Fork the project repository.
2. Create your feature branch following standard naming conventions: `feat/add-custom-animations` or `fix/native-canvas-leak`.
3. Ensure no lint errors are introduced (`flutter analyze`).
4. Submit a detailed Pull Request detailing the architecture modifications.

---

## License

This project is open-source software licensed under the **MIT License**. Feel free to use, study, and extend the codebase.
