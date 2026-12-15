# Publish Halla2 with Codemagic (no Mac needed)

Everything here is done in a web browser. Order: Firebase → GitHub → Apple/Google → Codemagic.

## 1. Firebase (backend)
1. console.firebase.google.com → **Add project** `halla2-app` → upgrade to **Blaze** (set a $25 budget alert).
2. **Authentication → Sign-in method → Phone → Enable.** Under "Phone numbers for testing" add `+961 70 000 001` / `123456` (for Apple's reviewer).
3. **Firestore Database → Create** (location `eur3`). **Storage → Get started.**
4. **Project settings → General → Add app:**
   - Android, package name `com.halla2.app` → download **google-services.json**
   - iOS, bundle ID `com.halla2.app` → download **GoogleService-Info.plist**
   - (optional) Web → copy the config object into a file `firebase-web-config.json` like `{"apiKey":"…","appId":"…","messagingSenderId":"…","projectId":"…","storageBucket":"…","authDomain":"…"}`
5. **Project settings → Service accounts → Generate new private key** → a JSON file (keep it secret).
   In Google Cloud console → IAM, give that service account the roles **Editor**, **Service Account User** and **Cloud Functions Admin** (needed to deploy).

## 2. GitHub (where Codemagic reads the code)
1. github.com → **New repository** `halla2-app`, **Private**.
2. Upload the project folder contents (drag & drop – GitHub accepts up to 100 files per upload, so upload folder by folder), plus:
   - `google-services.json` → into `android/app/`
   - `GoogleService-Info.plist` → into `ios/Runner/`
   - `firebase-web-config.json` → into `web/` (optional)
   (These Firebase files are not secret – they're meant to ship inside the app. Never upload the service-account JSON.)

## 3. Apple
1. developer.apple.com → **Certificates, IDs & Profiles → Identifiers → +** App ID `com.halla2.app`, tick **Push Notifications**.
2. **Keys → +** → tick **Apple Push Notifications service** → download the `.p8` → upload it in Firebase → Project settings → Cloud Messaging → Apple app configuration (with Key ID and Team ID).
3. appstoreconnect.apple.com → **Apps → +** New app (bundle `com.halla2.app`, SKU `halla2-ios`). Note the **Apple ID** number (App Information).
4. App Store Connect → **Users and Access → Integrations → App Store Connect API → +** key with **App Manager** role → download the `.p8`, note Key ID and Issuer ID.

## 4. Google Play
1. play.google.com/console → **Create app** `Halla2` (free, app).
2. Google Cloud console → create a **service account** → JSON key. In Play Console → **Users and permissions → Invite** that service account email with "Release apps to testing tracks" + "Manage releases".
3. You need an **upload keystore** (`.jks`) + its password and alias (provided separately, or make one with `keytool`).
4. Google only accepts API uploads after the first one: upload the first `.aab` (Codemagic → build artifacts) manually in Play Console → Testing → Internal testing.

## 5. Codemagic
1. codemagic.io → sign up with GitHub → **Add application** → pick the `halla2-app` repo → it detects `codemagic.yaml`.
2. **Team settings → Integrations → Developer Portal / App Store Connect → Connect** with the API key (name it exactly `Halla2 App Store Connect`).
3. **Team settings → Code signing identities:**
   - iOS: **Generate certificate** (Distribution) – Codemagic creates the App Store profile for `com.halla2.app` automatically.
   - Android: **Upload keystore**, reference name `halla2_upload`.
4. **App settings → Environment variables:**
   | group | variable | value |
   |---|---|---|
   | google_play | GCLOUD_SERVICE_ACCOUNT_CREDENTIALS (secure) | contents of the Play service-account JSON |
   | firebase | FIREBASE_PROJECT_ID | e.g. `halla2-app` |
   | firebase | FIREBASE_SERVICE_ACCOUNT (secure) | contents of the Firebase service-account JSON |
   | firebase | TOPUP_WHISH | your Whish number (shown to barbers) |
   | firebase | SUPPORT_WHATSAPP | e.g. `9617xxxxxxx` |
   | firebase | ADMIN_PHONE | your number, e.g. `+9617xxxxxxx` (after you've signed up in the app) |
5. In `codemagic.yaml` on GitHub, replace `APP_STORE_APPLE_ID: 0` with your app's Apple ID number.
6. Start builds, in this order: **Firebase backend** → **Android – Google Play** → **iOS – App Store**.
   - iOS build lands in **TestFlight** (~15 min after the build). Test it, then in App Store Connect fill the listing and **Submit for Review**.
   - Android build lands in **Internal testing** as a draft. Promote to Closed testing (12 testers / 14 days for new personal accounts), then Production.
7. After you sign up in the app with your own number, run **Firebase backend** once more – it makes you admin (Me → Admin).

Every later update: change the code on GitHub → run the two app workflows again. Build numbers go up automatically.
