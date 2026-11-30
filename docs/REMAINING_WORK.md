# Remaining Work

## Status

**Not ready for a controlled user pilot or public release.** The current local
branch has a redesigned Flutter flow and several client-to-Core-API integrations,
but important publishing, moderation, persistence, payment, deployment, and
device-verification work remains.

## UI follow-up after the learner booking redesign

The first implemented journey is Learner Home, Explore, tutor profile, slot
selection, review, confirmation, and Sessions. Tutor availability and booking
still use the existing free-session endpoints.

- Add a learner-entered booking topic when the booking API can store it and
  show it to the tutor. The review currently shows the tutor's published topic.
- Finish the remaining role-specific layouts, including grouped onboarding,
  desktop mentor queue and preview, tutor drafts and feedback, pre-call camera
  preview and permission recovery, and settings groups.
- Finish the course detail section navigation and desktop enrollment panel,
  desktop reader syllabus, lesson-linked chat references, and persisted resume.
- Add the remaining thumbnail/avatar transitions, booking sheet motion,
  completion and delivery feedback. Profile scrolling on representative Android
  hardware and test TalkBack, Malayalam names, and the software keyboard.
- Exercise the new, upcoming-session, and returning learner states against
  seeded staging accounts, including stale slots, booking retries, and both
  participants' calendars. Verify video, chat delivery and checkout with their
  required services and devices.

## Verified locally

- The sign-in, learner Home, Explore, tutor profile, booking, lesson, tutor Home,
  and mentor review layouts are captured at 360, 412, 768, and 1440 pixels in
  `docs/screens/before/` and `docs/screens/after/`.
- Flutter uses Core API endpoints for sign-up/sign-in/session restore, tutor and
  course catalogs, free session booking, free course enrollment and lesson
  completion, conversations/messages, and notification reads.
- The mobile client includes the Agora RTC dependency and a session controller
  for joining, leaving, media controls, reconnect state, and token renewal. This
  is code-level evidence only; it is not proof of working calls on devices.
- Paid enrollment is disabled in the pilot client. The Core API tests and build,
  session-engine tests, Flutter analyzer, and Flutter widget/layout tests pass;
  see `docs/TEST_RESULTS.md`.

## Must complete before a controlled pilot

- Configure a disposable PostgreSQL test database, verify/apply migrations, and
  test the client against running Core API and session-engine services.
- Replace Flutter's local-only course draft/submission and mentor review actions
  with the existing authenticated Core API review workflow. Implement durable
  lesson content and actual media upload before claiming course publishing is
  complete.
- Persist learner/tutor profile edits, report/block actions, account preferences,
  and notification read state throughout their screens; verify authorization
  across accounts.
- Complete the free booking flow against two authenticated accounts, verify the
  same server appointment is shown to both, and test stale slots and retries.
- Test Agora permissions, join/leave, remote video, token renewal, reconnect, and
  failure recovery with two physical Android devices.
- Review dependency advisories and run focused cross-service tests for
  enrollment, progress, session membership, chat membership, and notifications.

## Deliberately deferred or externally blocked

- Real-money payments, payouts, store billing, and payment-provider webhooks are
  outside the pilot scope. Keep mock-payment paths clearly labeled and do not
  represent local wallet or earnings values as real balances.
- Push notifications, moderation operations, and cross-device lesson-position
  resume require implementation and verification before being advertised.
- Live Render/Neon configuration, migration verification, Android signing, store
  declarations, and physical-device checks require external credentials,
  accounts, or devices. No production deployment or store submission is part of
  this work.
- Android now targets API 36 and release signing reads only
  `ANDROID_UPLOAD_KEYSTORE`, `ANDROID_UPLOAD_KEYSTORE_PASSWORD`,
  `ANDROID_UPLOAD_KEY_ALIAS`, and `ANDROID_UPLOAD_KEY_PASSWORD` from the build
  environment. Confirm the permanent application ID and configure these secrets
  before a signed release.
