# RUNCYRA

A Flutter application for tracking and exploring world-class athletes from around the globe.

## Features

- Browse athletes by continent (Africa, Asia, Europe, North America, Oceania, South America)
- Filter athletes by country within each continent
- Filter athletes by athletic discipline (track, field, combined events)
- View detailed athlete profiles with personal records
- Responsive design for both iOS and Android

## Data Models

The application includes the following data models:
- **Athlete**: Contains information about athletes including name, country, continent, disciplines, age, and personal records
- **Discipline**: Represents athletic disciplines with categories (Track, Field, Combined)
- **Country**: Contains country information including name, continent, flag, and ISO code

## Getting Started

1. Make sure you have Flutter installed (version 3.11.4 or higher)
2. Run `flutter pub get` to install dependencies
3. Run `flutter run` to start the application on your device or emulator

### Game Mode Unity Runtime

The game opens through the embedded Unity runtime by default on physical iOS
and Android devices. If you need to temporarily bypass native Unity while
diagnosing a device-specific crash, run:

```bash
flutter run --dart-define=DISABLE_UNITY_RUNTIME=true
```

Keep Unity runtime testing on physical devices; simulator support is limited by
the Unity embedding plugin.

When Unity content changes, refresh the iOS Unity export and matching native
framework together:

```bash
scripts/build_unity_ios.sh Debug
```

This avoids mixing new Unity `Data` with an older `UnityFramework.framework`,
which can crash when entering game mode.

## AWS Authentication & Cloud Backup

Authentication and cloud backup are orchestrated using native AWS Serverless REST endpoints with custom HMAC-SHA256 request signatures.

Provide these configuration parameters at build time:

- `AWS_ENDPOINT`: Endpoint for AWS Serverless Gateway (e.g. `https://REDACTED_AWS_ENDPOINT`)
- `HMAC_SECRET_KEY`: Secret key used for signing requests (e.g. `REDACTED_HMAC_KEY`)
- `GOOGLE_WEB_CLIENT_ID`: Google OAuth web client ID
- `GOOGLE_IOS_CLIENT_ID`: Google OAuth iOS client ID

You can pass them via `--dart-define` when running or building the app:

```bash
flutter run \
  --dart-define=AWS_ENDPOINT=https://REDACTED_AWS_ENDPOINT \
  --dart-define=HMAC_SECRET_KEY=REDACTED_HMAC_KEY \
  --dart-define=GOOGLE_WEB_CLIENT_ID=your-web-client-id \
  --dart-define=GOOGLE_IOS_CLIENT_ID=your-ios-client-id
```

## Project Structure

```
lib/
├── main.dart              # Application entry point
├── models/                # Data models
├── screens/               # UI screens
├── widgets/               # Reusable widgets
├── services/              # Business logic and integrations
└── utils/                 # Shared helpers
```

## Future Enhancements

- Connect to real athletic data API
- Add search functionality
- Implement user authentication and favorites
- Add training log and performance tracking
- Include competition calendars and results
- Add social sharing capabilities

## Dependencies

- Flutter SDK
- Material Design components

## License

This project is open source and available for personal and educational use.
