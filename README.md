# E.ROBOT AI PRO

E.ROBOT is a Flutter Android terminal for a Deriv MetaTrader 5 account, with a
Firestore-backed control plane and a Python trading worker for a Windows VPS.
The app opens directly into its three tabs (Chart, Robot, Chat) and silently
creates a Firebase anonymous session; there is no sign-in screen. A one-time
risk notice is shown without blocking access to the app.

> **Risk warning:** Algorithmic trading involves substantial risk of loss. High
> leverage can magnify losses. Test on a Deriv-Demo account before connecting
> real funds. Signals are indicators, not predictions or guarantees. Enable
> real-account trading only if you understand that losses can exceed your
> expectations.

## Mobile app setup

1. Install Flutter stable and Android Studio / Android SDK. Generate the
   Android host project from this Flutter package by running
   `flutter create --platforms android --project-name erobot_ai --org com.erobot .`
   in the repository root, followed by `python3 scripts/configure_android.py`.
   The configured permanent Android package ID is `com.erobot.ai`.
2. Create a Firebase project and register an Android app with package ID
   `com.erobot.ai`.
3. Enable **Authentication → Anonymous** and create a Cloud Firestore database.
   Deploy `firebase/firestore.rules` to that database.
4. Add the Android `google-services.json` file to `android/app/`. Configure
   Firebase Cloud Messaging for the same project. Do not commit credentials.
5. From the project root run `flutter pub get`, then `flutter run`.

Firebase initialization uses the native Android Firebase configuration.
The first launch starts an anonymous session and creates `users/{uid}` with
demo defaults. The robot tab writes account settings and commands to Firestore.
Notifications are opt-in through the Android notification permission.

## Downloading and publishing Android builds

For a Firebase-free personal preview APK, open the repository's **Actions**
tab, choose **Personal Android preview APK**, and select **Run workflow**.
The same build runs automatically when the app branch is updated. When it
finishes, open the workflow run and download the
`erobot-personal-preview-apk` artifact. Install its APK on your Android phone.
This preview stores only basic preferences locally; Firebase, terminal
connection, trading, live prices, chat, and notifications are intentionally
unavailable until Firebase and the Windows VPS bot are configured. The preview
APK is signed with a disposable key and is not suitable for publishing or
upgrading to future signed releases.

The GitHub Actions workflow `.github/workflows/android-release.yml` builds a
signed installable APK and a signed Android App Bundle (AAB) when a `v*` tag is
pushed. It publishes both files as assets on a GitHub Release. Anyone can
download the APK from that public release and sideload it on an Android phone
after allowing installs from their browser. The AAB is the artifact to upload
to Google Play Console; publishing there requires the owner's Play developer
account, store listing, content declarations, and review.

Before tagging a release, configure these repository Actions secrets:

| Secret | Value |
| --- | --- |
| `FIREBASE_ANDROID_CONFIG` | Full contents of the Firebase Android `google-services.json` for package `com.erobot.ai` |
| `ANDROID_KEYSTORE_BASE64` | Base64 encoding of the private release keystore |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_ALIAS` | Signing key alias |
| `ANDROID_KEY_PASSWORD` | Signing key password |

Create a long-lived upload keystore once with `keytool -genkeypair -v
-keystore erobot-release.jks -alias erobot-release -keyalg RSA -keysize 2048
-validity 10000`, then store it and its passwords securely. Keep a private
backup: every app update must use the same signing key. Never commit the
keystore or share it in chat. Encode the file as Base64 on a trusted machine
and add the values as Actions secrets in the repository settings. Once the
Firebase app is configured and all signing secrets are present, merge the
release-ready app to the default branch and push a version tag, for example
`git tag v1.0.0 && git push origin v1.0.0`. The workflow then publishes APK and
AAB assets on the public GitHub Release.

**Download privacy:** this GitHub repository is currently public. Workflow
artifacts and release assets in a public repository are accessible to others,
not only the repository owner. Don't upload personal account credentials or
private signing keys into the preview build. To restrict APK downloads, the
repository owner must move the project to a private GitHub repository.

## Windows VPS bot setup

The MetaTrader 5 terminal and its Python package require **Windows**. Use
Windows Server or a Windows GUI VPS with a signed-in desktop session; Linux,
macOS, WSL, and headless Wine are not supported. The worker exits immediately
with a clear message on non-Windows platforms.

1. Install Python 3.11 (64-bit), the MetaTrader 5 desktop terminal, and log in
   to the Deriv MT5 account you intend to use. Confirm the terminal is connected
   before launching the worker.
2. Copy this repository to the VPS. In a Python 3.11 virtual environment, run
   `py -3.11 -m pip install -r bot/requirements.txt`.
3. Create a Firebase service account with the minimum Firestore and FCM
   permissions required by the worker. Store its JSON key outside the
   repository with access limited to the Windows service account. Never place
   the key in the app or commit it.
4. Enable Firebase Anonymous Authentication and create a user by opening the
   app. Configure the worker environment variables `GOOGLE_APPLICATION_CREDENTIALS`
   to the service-account JSON file path and `EROBOT_UID` to the anonymous
   user's Firebase UID, then run `py -3.11 bot/bot.py`.
5. Keep the terminal and worker running in the same interactive Windows user
   session. Verify connection and status in the Robot tab before starting.

The worker polls every two seconds. `/connect` initializes MT5 from the
credentials stored in that user's Firestore document; `/start` activates the
state machine, `/stop` returns it to armed, and `/close_all` requests closing
all positions. When active, it evaluates the selected symbol on H1 with EMA 60
and EMA 200, places a market order when that symbol has no open position, uses
the configured stop loss and take profit, caps volume by both configured lots
and the risk-per-trade budget, and disarms when the realized daily loss limit
is reached. It publishes the latest 200 candles, account statistics, closed
trades, indicator signals, FCM alerts, and an indicator-based response to chat
messages mentioning gold/XAUUSD.

## Important credential and deployment notes

The requested account fields include `mt5_password` in Firestore so a worker
can connect unattended. Firestore rules restrict each app user to their own
document, but a Firestore document is not a secrets vault: project
administrators and service accounts with access can read that password. Use a
dedicated demo account during testing, restrict service-account access, rotate
the MT5 password if it is exposed, and do not use this sample deployment for
funds you cannot afford to lose. Firebase Admin SDK credentials bypass
Firestore security rules.

Never run multiple workers for the same UID: they can race to process commands
and place duplicate orders. Keep the bot on a secured, patched Windows VPS,
restrict RDP and service-account file permissions, and stop the worker before
changing account credentials. Chat responses and FCM notifications depend on
the bot worker being online.
