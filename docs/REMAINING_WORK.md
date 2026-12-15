# Buddy Mentor prototype roadmap

The free pilot has five milestones. Staging checks use the isolated Neon branch and local services. The public Render service has a separate release.

| Order | Milestone | Verified | Remaining |
| --- | --- | --- | --- |
| 1 | Accounts and bookings | Four role accounts signed in. An admin created a mentor, approved a class and made it visible to students. Two students booked, retried and recovered their bookings after signing back in. | Independent age verification, user blocking and reporting, attendance and waitlists. |
| 2 | Private and group classrooms | Course enrollment, student requests, tutor invitations and private-room access were exercised. Independent Edge clients received audio and decoded the other participants' video in two-person and three-person Agora calls. | Test camera and microphone permissions, reconnects and hardware on physical phones. |
| 3 | Courses and study materials | Tutor submission, admin approval, publication, enrollment, lesson completion, note sharing and download were exercised through the API. | Assessments, verified reviews, direct video uploads and learning analytics. |
| 4 | Chat, notifications and email | Cross-account chat and durable inbox entries for enrollment, invitations, booking, class edits and cancellation were exercised. Email verification and password reset endpoints were checked with staged one-time tokens. | Verify SendGrid delivery in an authorized inbox. Device push, timed reminders and live chat delivery remain open. |
| 5 | Shared release | The public Core API readiness endpoint returned HTTP 200 and reported a database connection. | Deploy the tested web client, Core API and session engine together, apply the matching migration, then repeat the checks on their public URLs. Paid checkout and payouts are deferred beyond the free pilot. |

## Repeat the staging checks

From the Core API directory, build with npm run build. Run the following commands with the existing staging settings file.

~~~powershell
node --env-file=../../.env.staging.local scripts/check-staging-booking.cjs
node --env-file=../../.env.staging.local scripts/check-staging-calls.cjs --browser
~~~

The booking check creates rehearsal accounts and a class, reschedules the class and cancels it. The media check creates a course, bookings, messages, notifications, notes and call sessions on staging. It uses real Agora credentials and synthetic cameras and microphones. For the browser run, build the call probe from the mobile directory first.

~~~powershell
flutter build web --no-pub --release --no-web-resources-cdn --output=build/call-probe --target=test/call_media_probe.dart --dart-define=SESSION_ENGINE_BASE_URL=http://127.0.0.1:34895
~~~
