# Candela Mobile (Flutter)

The mobile client for **Candela**, an urban nightlife and social discovery platform built with **Flutter & Dart**. 

The application enables users to discover physical venues, coordinate plans with friends, verify physical attendance via GPS and photo check-ins, earn points, track streaks, and follow live activity feeds across Barranquilla and Bogotá.

---

## 📱 Features

- **🗺️ Geospatial Venue Discovery**: Interactive map displaying nearby venues, bars, and clubs with real-time distance calculations and venue details.
- **📸 GPS-Verified Check-Ins**: Two-phase check-in flow requiring physical GPS proximity and photo verification uploaded via presigned S3 URLs.
- **🔥 Live Activity Feed**: Chronological and algorithmic activity feed of friend check-ins, comments, and city highlights.
- **👥 Social Outing Plans**: Create public or friends-only plans, manage RSVPs, and coordinate meeting points.
- **🏆 Gamification & Streaks**: Weekly outing streaks, tier badges, point system, and regional leaderboards.
- **🔐 Secure Authentication**: JWT authentication with rotating sessions, Google OAuth flow with age-gate validation (18+ requirement).

---

## 🛠 Tech Stack

| Layer | Technology | Details |
| :--- | :--- | :--- |
| **Framework** | **Flutter 3.x (Dart 3.x)** | Cross-platform mobile architecture (iOS & Android). |
| **State Management** | **Riverpod 3** | Session (`authProvider`) and domain providers with explicit cross-tab invalidation. |
| **Navigation** | **go_router** | Declarative routes, auth redirect, `StatefulShellRoute` for the 4 tabs, deep links. |
| **Networking** | **Dio** | `ApiClient` + injectable repositories; `AuthInterceptor` (queued) with single-flight token refresh. |
| **Maps & Geo** | **MapLibre GL + Geolocator** | OpenFreeMap vector tiles with bundled Mecha day/night styles, clustered GeoJSON layers. |
| **Media & Storage** | **Camera + Dio upload** | In-app capture; photo `PUT` to the presigned MinIO/S3 URL without auth headers. |
| **Auth** | **Google Sign-In & JWT** | Tokens in `flutter_secure_storage`; silent refresh, `/welcome` redirect on expiry. |

---

## 📂 Architecture & Directory Structure

```text
lib/
├── app/                        # Feature screens and UI controllers
│   ├── map/                    # MapLibre map, GeoJSON layers, map chrome and sheets
│   ├── checkin_screen.dart     # Two-phase check-in UI and camera integration
│   ├── feed_screen.dart        # Paginated city feed (feedProvider)
│   ├── friends_screen.dart     # Friend management and friend requests
│   ├── place_sheet.dart        # Place sheet + PlaceDetailScreen (/places/:placeId)
│   ├── plans_screen.dart       # Plans tabs + PlanDetailScreen (/plans/:planId)
│   ├── profile_screen.dart     # User profile, badges, and streak history
│   ├── user_profile_sheet.dart # Public profile sheet + UserProfileScreen (/u/:username)
│   └── home_shell.dart         # Tab shell for the StatefulShellRoute (nav bar + check-in FAB)
├── auth/                       # Authentication flow
│   ├── login_screen.dart       # Standard email/password login
│   ├── join_screen.dart        # Account registration with age check
│   └── google_flow_button.dart # Google OAuth authentication
├── models/                     # Immutable data models and DTOs
│   ├── checkin.dart            # Check-in entity and upload state
│   ├── place.dart              # Venue and geospatial coordinate models
│   ├── plan.dart               # Outing plans and participant records
│   └── user.dart               # User profiles and gamification stats
├── providers/                  # Riverpod state
│   ├── network_providers.dart  # dioProvider, uploadDioProvider, apiClientProvider, *ApiProvider
│   ├── auth_provider.dart      # authProvider (session) + routerRefreshProvider
│   ├── places_provider.dart    # location, category filter, nearby places, place detail
│   ├── feed_provider.dart      # paginated feed + activeFriendsProvider
│   ├── plans_provider.dart     # my plans, nearby open plans, map plan pins, plan detail
│   ├── profile_provider.dart   # my profile, my check-ins, public profiles
│   ├── friends_provider.dart   # friends + incoming/outgoing requests
│   └── invalidation.dart       # invalidateAfterCheckIn / PlanMutation / SocialMutation / AllUserData
├── router/
│   ├── routes.dart             # Route path constants and typed builders
│   └── app_router.dart         # goRouterProvider: redirects, shell, deep links
├── services/                   # Infrastructure and API client adapters
│   ├── api/                    # ApiClient + AuthInterceptor (Dio) and domain repositories
│   ├── auth_service.dart       # TokenStorage, AuthResult, ApiException
│   ├── google_signin_service.dart # Google SDK wrapper
│   └── location_service.dart   # GPS position provider and permission handler
├── config.dart                 # Application configuration and endpoints
├── main.dart                   # Application entry point
└── theme.dart                  # Typography, colors, and design tokens
```

---

## 🚀 Getting Started

### Prerequisites

- Flutter SDK `^3.12.1` or higher ([Installation Guide](https://docs.flutter.dev/get-started/install))
- Android Studio / Xcode for mobile emulation or physical device debugging
- Running backend service ([candela-api](https://github.com/CubicMaldo/candela-api)) or staging endpoint

### Configuration

Copy the example environment configuration:

```bash
cp .env.json.example .env.json
```

Available `--dart-define` keys (all optional):

```json
{
  "API_BASE_URL": "http://10.0.2.2:8080",
  "MAP_STYLE_DARK_URL": "",
  "MAP_STYLE_LIGHT_URL": ""
}
```

- `API_BASE_URL`: API host **without** the `/api` suffix (paths add it). Defaults to `http://10.0.2.2:8080`, the Android emulator alias for your host's `localhost`; release builds must pass an `https` URL.
- `MAP_STYLE_DARK_URL` / `MAP_STYLE_LIGHT_URL`: remote MapLibre style JSON. Leave empty to use the bundled `assets/map/style_night.json` / `style_day.json`. A custom style must serve the `Noto Sans Regular` glyphs used by the cluster counts.
- The Google OAuth web client ID is the `googleServerClientId` constant in `lib/config.dart` (empty hides the Google button).

The map needs iOS 15.5+ (MapLibre requirement) and Android minSdk 24.

### Running the App

1. Install dependencies:
   ```bash
   flutter pub get
   ```

2. Run the application:
   ```bash
   flutter run --dart-define-from-file=.env.json
   ```

3. Run the automated tests:
   ```bash
   flutter test
   ```

---

## 🗺️ Roadmap & Planned Work

Active frontend development roadmap (>20 hours of planned work):

- [ ] **Offline Caching & State Persistence**:
  - [ ] Implement local database storage (Hive / Isar) for offline feed reading and venue caching.
  - [ ] Optimistic UI updates with offline-first check-in queue that retries upon reconnecting.
- [ ] **Push Notifications & Real-Time Sync**:
  - [ ] Integrate Firebase Cloud Messaging (FCM) for background alerts (nearby friends, plan invites).
  - [ ] WebSocket / SSE consumer for live map presence and instant activity updates.
- [ ] **Media & UX Performance**:
  - [ ] Progressive blurhash image placeholders for fast feed scrolling.
  - [ ] Custom crop and compression pipeline before MinIO photo check-in uploads.
- [ ] **Automated Testing Suite**:
  - [ ] Golden UI tests for responsive device layouts (phones & tablets).
  - [ ] End-to-end integration tests using `flutter_test` covering auth and check-in flows.

---

## 📄 License

This project is licensed under the **MIT License**. See the [LICENSE](LICENSE) file for details.
