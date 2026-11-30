# Test Results

## UI verification on 2026-11-29

- Flutter static analysis reported no issues. The standard widget suite passed
  all 37 tests, including 32 screen renders across 360, 412, 768, and 1440 px.
- The learner journey test runs at 360 px, 130% text size and reduced motion.
  It searches for a tutor, reviews a slot, waits for confirmation, opens
  Sessions and returns to the original search. Availability and booking use
  test fixtures in this check.
- The shared theme's white-on-blue button contrast is 7.48:1. Secondary text on
  the app canvas is 5.99:1. Text on the three status backgrounds ranges from
  5.72:1 to 5.94:1.
- Chrome ran the packaged web app at a 412 px viewport. With intercepted API
  responses it signed in, searched for a tutor, reviewed and confirmed a booking,
  and opened Sessions. See the [browser walkthrough](screens/learner-booking-preview.gif)
  and the [screen comparison](screens/README.md).
- The release build passed. The staging files in `backend/core-api/public`
  were compared byte-for-byte with the web build output.
- Local preview from the repository root uses
  `python -m http.server 8715 --bind 127.0.0.1 --directory backend/core-api/public`.
  The release build uses the same Core API and session engine URLs as the
  previous bundle. Production deployment is a separate owner action.

## Earlier validation on 2026-11-28

- Flutter: `flutter analyze` passed with no issues.
- Flutter: `flutter test` passed (33 tests), including layout checks for eight
  screens at 360, 412, 768, and 1440 pixels.
- Core API: `npm test -- --runInBand` passed (4 suites, 32 tests).
- Core API: `npm run build` passed.
- Session engine: `python -m pytest -q` passed (41 tests).
- `git diff --check` is run before publishing changes.
- Flutter web: `flutter build web --release` passed.
- Android release: not verified. The attempt stopped while Gradle created its
  8.12 API JAR; the system drive had about 158 MB free. The project is now set
  to Gradle 8.13, AGP 8.12.2, Kotlin 2.4.20, and API 36, but the updated build
  has not been rerun. Flutter Doctor also reports missing Android command-line
  tools and unaccepted SDK licenses; release signing secrets are not configured.

These are local automated checks. They do not verify a live PostgreSQL
deployment, cross-account behavior against deployed services, production
configuration, Agora calls on physical devices, or Android store readiness.
