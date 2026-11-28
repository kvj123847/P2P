# Test Results

Local validation run on 2026-11-28:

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
