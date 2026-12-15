# Halla2 for Him – iOS & Android app

Flutter app + Firebase backend. One app, two sides: **clients** find, chat with and book barbers; **barbers** receive requests instantly (push + in-app), accept, chat, and complete cuts. Halla2's **10% commission** and the **$30/month membership (after a 3-month free trial)** are deducted automatically from each barber's Halla2 wallet.

```
lib/                 Flutter app (screens/, repo.dart = all Firebase calls, util.dart = matching & slots)
functions/index.js   Cloud Functions: notifications, wallet deduction, membership, auto-complete, admin, account deletion
firestore.rules      Security rules (money fields can only be changed by Cloud Functions)
storage.rules        Photo upload rules
web/privacy.html     Privacy policy  ·  web/terms.html  Terms of use  (hosted with Firebase Hosting)
tests_e2e/           Automated tests (backend: 47 checks, UI two-phone test: 19 checks)
test/                Unit tests
```

## Money rules (editable without an app update)
Firestore document `config/app`:
| field | default | meaning |
|---|---|---|
| commissionRate | 0.10 | deducted from the barber wallet when a booking is completed |
| membershipFee | 30 | monthly, after the trial |
| trialDays | 90 | free membership period from sign-up |
| creditLimit | 20 | barber is hidden from new clients when owing more than this |
| lowBalanceWarn | 15 | barber gets a "pay your balance" notification below −$15 |
| weeklyDue | true | every Sunday the balance is fixed; unpaid by Wednesday night → hidden until paid |
| autoCompleteHours | 3 | accepted bookings auto-complete 3h after the end time (so commission can't be skipped) |
| topUpWhish / topUpOmt | "" | your Whish number / OMT name shown to barbers |
| supportWhatsApp | 96171875628 | support number (digits only) |

Admins: create a document `admins/{yourUid}` (any content). Admins see **Me → Admin**: approve barbers, credit top-ups, view reports.

## Run locally against emulators
```
cd functions && npm install && cd ..
firebase emulators:start --only auth,firestore,functions,storage --project demo-halla2
flutter run -d chrome --dart-define=EMULATOR_HOST=localhost
node tests_e2e/backend.test.js        # backend test (emulators running)
```

## Publishing
See **CODEMAGIC_SETUP.md** – builds and publishes to both stores from the browser, no Mac needed.

## Production setup by hand (short)
1. Firebase project (Blaze plan) → enable Authentication › Phone, Firestore, Storage.
2. `flutterfire configure --project <id> --platforms ios,android,web` (overwrites lib/firebase_options.dart).
3. `firebase deploy --only firestore,storage,functions,hosting --project <id>` (after `flutter build web`).
4. Create `config/app` and `admins/{uid}` documents. Update `K.privacyUrl`, `K.termsUrl`, `K.supportWhatsApp` in lib/config.dart.
5. iOS: upload an APNs key in Firebase › Cloud Messaging; in Xcode add **Push Notifications** and **Background Modes › Remote notifications**; add the `REVERSED_CLIENT_ID`/encoded app id URL scheme for phone sign-in.
6. `flutter build ipa` → upload with Transporter → App Store Connect. See the publishing guide for the full checklist.
