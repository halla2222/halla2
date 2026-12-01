# Halla2 for iPhone

This rebuild contains an Xcode project for iPhone on iOS 17 or later, a locally bundled booking interface, and a Supabase backend. The iOS app includes Keychain-backed live sessions, the system photo picker through WebKit, and an EventKit editor for adding confirmed appointments to Calendar. The bundled UI uses no external JavaScript, fonts, or CDN.

## Try a booking

Open Halla2-Demo.html from the project root in a browser. The standalone preview stores demo data on that device. Select Karim N., choose a service and time, and request an appointment. In Account, switch to Barber and confirm it. Switch to Shop owner to see it across the team. In the client workspace, check the updated status. Demo conversations support images, reporting and blocking. Reset demo data in Account clears the local sample.

## Run the iPhone app

Open Halla2.xcodeproj in Xcode 26 or later. Select the Halla2 scheme and an iPhone simulator, then Run. The iPhone target uses the live project configured in App/Web/config.js. On an empty directory, tap **Try the demo** to try sample accounts. The draft bundle identifier is com.halla2222.halla2. Confirm its availability in the publisher's Apple account before signing. No development team is assigned in the source.

The GitHub Actions workflow runs Node booking-rule tests, builds the simulator app, and makes an unsigned device archive on macOS. To deliver a signed build, select the publisher's enrolled Apple Developer team in Signing & Capabilities, select a generic iOS device and use Product → Archive → Distribute App → App Store Connect. Create or select the matching app record, wait for processing and test the build through TestFlight.

[Apple upload guide](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/) · [Apple submission guide](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-app/)

## Live Supabase and Lebanese mobile sign-in

The Frankfurt Halla2 project contains the migrations in backend/. The app ships its client-safe publishable key. Protected booking operations require a verified Lebanese mobile. Local, +961 and 00961 forms are normalized to E.164. Arabic-Indic and Persian digits are supported. Both the client and the database use the Lebanese mobile-number classification from libphonenumber-js 1.13.17. Review this metadata periodically as number ranges change.

Phone authentication was disabled when checked. Enable Phone in Supabase Authentication → Sign In / Providers and connect an SMS provider with Lebanese delivery. In Authentication → Hooks, select public.h2_before_signup as the Before User Created hook. Configure the SMS provider's allowed destinations and abuse limits for Lebanon. Run a real SMS sign-in on a consenting tester's number before opening the service. Test-only numbers or codes belong in provider test settings and App Review notes. The retail client has no OTP override.

[Phone setup](https://supabase.com/docs/guides/auth/phone-login) · [Before User Created hook](https://supabase.com/docs/guides/auth/auth-hooks/before-user-created-hook)

## Shop setup and privacy

A signed-in client can open Account → Join as barber or shop owner. A new owner creates a new shop. Use Team → Create a barber invite to issue a single-use, 48-hour code. A barber can join by entering the code or create an independent profile. Staff can publish available hourly slots. Appointments reserve one slot for services of up to 60 minutes. Starter service prices in USD are haircut $20, beard trim $12, and haircut and beard $30. Confirm these with the operator before opening live bookings.

Live and demo records are separate. Members see their own bookings, barbers see theirs, and owners see their shop's bookings. Chat belongs to the client and barber. The operator should monitor h2_internal.reports, follow up on abuse and provide an accessible support contact. Deleting a client removes associated bookings and conversations. Removing a barber account closes the profile and upcoming appointments. Owner succession or shop transfer requires operator attention.

## Verification

Run `node --test tests/core.test.cjs`. This covers Lebanese number normalization, Beirut summer/winter times, reservation retries, conflicts, access, cancellations, home visits, messaging, blocking and opening hours. The project was also exercised in a phone-sized browser and against PostgreSQL. Final iPhone device testing, live SMS, Apple signing and TestFlight distribution require the publisher's configuration. Store copy and release inputs are in store/App-Store.md.
