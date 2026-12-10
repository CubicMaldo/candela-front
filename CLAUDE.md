# Candela Front — Developer & Design Context

## Project documents (read before any task)
- `../CANDELA_ESPECIFICACIONES_FUNCIONALES.md` — product spec, voice & tone,
  visual identity system (section 3), screen architecture (section 6)
- `../CANDELA_MVP_1.0.md` — MVP scope, frontend changes section 8
- `../CANDELA_API_CHANGELOG.md` — full API contract, all endpoint responses

## Design system — non-negotiable (v3 "Mecha")
Brand color:       Brasa          #E3884A  (only for live elements: embers, mecha, heat, and check-in; never on chips, tabs, titles, or primary buttons)
  Light ink/ember: #A4501C (text/mecha), #D2733A (ember fill)
  Warm ember:      #FFF3E6 (ember point on brasa in dark check-in CTA)
Dark palette:      bg #121110, s1 #1C1B19, s2 #262422, t1 #F2EFEA, t2 #A8A39C, t3 #847F78, sage #7FAE90, red #E2726A
Light palette:     bg #F4F3F0, s1 #FFFFFF, s2 #EAE8E4, t1 #161513, t2 #5E5A55, t3 #736E68, sage #4A765B, red #B3261E
Tokens:            Resolve via `context.palette` (`CandelaPalette.night` / `.day`). Access and camera screens always use night (`AlwaysNight` or `CandelaPalette.night`).

Typography: Bricolage Grotesque exclusively (bundled asset `assets/fonts/BricolageGrotesque.ttf`, family `Bricolage`; never `google_fonts`)
  Use `candelaType(size:, weight:, color:, width:, tabular:)` or `displayType(color)` from `lib/theme.dart`.
  Weights:         400 and 500 only (hierarchy by size and color, never bold).
  Scale:           34 (display screen titles, wdth 88) / 28 / 22 / 17 / 15 / 13 / 11.

Brand mark:        `BrandMark` — a C-shaped mecha (wick) open to the right with the ember at the upper tip. No flames anywhere.
Live indicator:    `Mecha` — ring burning down clockwise with remaining time.
Check-in button:   `BrandMark`, floating above nav bar. Brasa `#E3884A` in dark mode; near-black `#161513` with brasa ember point in light mode.
Layout & chrome:   Border radius: 16px cards, 14px buttons, 12px medium/inputs, 10px small/chips, 20px sheets. Screen margins: 20px. Card padding: 16px. Card gap: 12px.
                   Lists use open rows separated by `Hairline`. Cards (`AppCard`) are only for objects (a plan, a photo).
                   No decorative pills, glows, color gradients, or exclamation marks.

## Architecture rules
- No business logic in widgets. Widgets render state, do not compute it.
- JWT stored exclusively in flutter_secure_storage. Never plain storage.
- A 401 first triggers one silent refresh; a 401 that survives it clears the tokens and redirects to `/welcome`.
- API base URL configured as a single constant (`apiBaseUrl` in `lib/config.dart`), not hardcoded per screen.
- All Dart code, model fields, and method names in English.
- All UI strings shown to users in Spanish (Candela voice).

## Client architecture
Networking (`lib/services/api/`, `lib/providers/network_providers.dart`):
- `dioProvider`: `Dio` with `baseUrl: apiBaseUrl`, `apiTimeout`, and `AuthInterceptor` (a `QueuedInterceptor`).
  It injects `Bearer` unless `extra['auth'] == false`. On a 401 it refreshes once via `POST /api/auth/refresh`, using an
  interceptor-free `Dio`, and retries once. Concurrent 401s share a single refresh. `account no longer active` skips the
  refresh. A failed refresh clears `TokenStorage` and calls `authProvider.expireSession()`.
- `ApiClient(dio)` maps HTTP errors to `ApiException` with the Spanish messages. Repositories (`AuthApi`, `PlacesApi`,
  `PlansApi`, `FeedApi`, `UsersApi`, `CheckInApi`, `MiscApi`) are instances exposed as `*ApiProvider`. Never call them statically.
- `uploadDioProvider`: plain `Dio` without base URL or `AuthInterceptor`, used only for the presigned MinIO/S3 photo `PUT`
  (after `ApiClient.sanitizeUploadUrl`). Never add `Authorization` there; it breaks the S3 signature.
- `TokenStorage` (`flutter_secure_storage`) is reached through `tokenStorageProvider`.

State (`lib/providers/`, Riverpod 3; `ProviderScope` has automatic retry disabled):
- Session: `authProvider` (`AuthStatus`, `setAuthenticated` / `signOut` / `expireSession`) and `routerRefreshProvider`.
- Domain: `userLocationProvider` (Barranquilla fallback), `selectedCategoryProvider`, `nearbyPlacesProvider` /
  `filteredPlacesProvider`, `placeDetailProvider(id)`, `feedProvider` (paginated, `loadMore()` / `refresh()`),
  `activeFriendsProvider` (derived from the feed), `plansProvider`, `nearbyOpenPlansProvider`, `openPlansOnMapProvider`,
  `planDetailProvider(id)`, `myProfileProvider`, `myCheckInsProvider`, `publicProfileProvider(username)`, `friendsProvider`.
- Screens `ref.watch` these and call `ref.read(*ApiProvider)` only for mutations. After every mutation call the matching
  helper in `lib/providers/invalidation.dart` (`invalidateAfterCheckIn`, `invalidateAfterPlanMutation`,
  `invalidateAfterSocialMutation`, passing `ref.invalidate`). Sign-out and expiry run `invalidateAllUserData`.

Navigation (`lib/router/`, `go_router`):
- Paths live only in `routes.dart` (`Routes.*`, `Routes.placeById/planById/userByName`). Never hardcode a path or push a `MaterialPageRoute` to a routed screen.
- `goRouterProvider` (`app_router.dart`): auth redirect driven by `routerRefreshProvider`, plus a
  `StatefulShellRoute.indexedStack` for `/map`, `/feed`, `/plans` and `/profile`, rendered by `HomeShell(navigationShell:)`.
  Root routes use the Cupertino slide: `/checkin`, `/places/:placeId`, `/plans/:planId`, `/u/:username`, `/friends`,
  `/history` and `/settings`.
- Bottom sheets (`showPlaceSheet`, `showUserProfileSheet`, `OpenPlansSheet`) and `showPhotoViewer` stay imperative.

Map (`lib/app/map/`, `maplibre_gl`):
- Vector tiles from OpenFreeMap with the bundled Mecha styles `assets/map/style_night.json` and `style_day.json`, chosen
  by effective brightness. Override them with `--dart-define=MAP_STYLE_DARK_URL` / `MAP_STYLE_LIGHT_URL`.
- Places use one clustered GeoJSON source with native layers. Active places, plans and badges are offscreen bitmaps drawn
  in Bricolage and registered with `addImage`. Taps arrive through `onFeatureTapped`, routed by layer id.
- Rotation is enabled, with a reset-north control shown while the bearing is not 0. Basemap labels use Noto Sans glyphs
  from OpenFreeMap, the only exception to Bricolage.
- Keep GeoJSON conversion in pure functions in `map_components.dart` (covered by `test/map_interactions_test.dart`).

## Screen structure (4 tabs + floating check-in button)
Tab 1 — Map (default home screen)
Tab 2 — Feed (city scroll)
Tab 3 — Plans (replaces Challenges)
Tab 4 — Profile (own profile)
Floating — Check-in button (`BrandMark`, always visible above nav)

## Key behavioral rules
- Feed shows ONLY check-in photos from active events (last 4h).
  No plan_completed events in the feed.
- Photos are ephemeral by default. photo_is_permanent is opt-in.
- Points are private. Never show another user's point total unless
  they have ranking_opt_in = true.
- Badge levels: "Nuevo en la vuelta", "Callejero", "Parroquiano",
  "Teso", "Leyenda"
- Dark mode activates automatically by OS setting, manually forceable.
  Access and camera screens always render in night mode (`AlwaysNight`).