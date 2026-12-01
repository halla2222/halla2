# Halla2 for Android

This app bundles the shared booking, messaging and account interface from App/Web. The Android host provides a system photo picker, calendar handoff and Keystore-backed session storage. It targets Android 16 and supports Android 8.0 or later with an up-to-date Android System WebView.

The Android workflow runs the booking tests, creates an installable debug APK and builds an unsigned release Android App Bundle. Use the debug APK for device testing. For Google Play, sign the release bundle with the publisher's upload key and use Play App Signing.

The proposed package name is com.halla2222.halla2. Keep the upload key in the publisher's secure storage. Verify the package name before the first upload. The existing Lebanese SMS setup is shared with iOS and needs live provider configuration before launch.
