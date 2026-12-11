# JERICHO

This is the Element X Android client rebranded as **JERICHO**, a private messenger.
Upstream: https://github.com/element-hq/element-x-android (AGPL-3.0-only).

## What is different from upstream

- Package `chat.jericho.app`, app name `JERICHO` (`plugins/src/main/kotlin/config/BuildTimeConfig.kt`).
- Launcher icons and splash colours use the JERICHO gate logo on navy (`appicon/element`, `app/src/main/res/values/colors.xml`).
- The app opens the owner's room on start (`appconfig/.../JerichoConfig.kt`, used by `features/home/impl/.../HomeView.kt`).
- Release builds can be signed with the JERICHO key from the environment: `JERICHO_STORE_FILE`, `JERICHO_STORE_PASSWORD`, `JERICHO_KEY_ALIAS`, `JERICHO_KEY_PASSWORD`. Without them the release build falls back to the debug key.
- `.github/workflows/jericho.yml` builds the F-Droid flavour and uploads a signed APK.

## Which flavour and why

Build `fdroid`, not `gplay`. The F-Droid flavour uses UnifiedPush instead of Firebase Cloud Messaging, so
no Google services, no Firebase project and no push gateway of our own are needed:

    matrix.org  ->  ntfy.sh Matrix gateway  ->  ntfy app (UnifiedPush distributor)  ->  JERICHO

The app derives the gateway from the distributor endpoint (`DefaultUnifiedPushGatewayResolver`) and only
accepts it when `/_matrix/push/v1/notify` answers `{"unifiedpush":{"gateway":"matrix"}}`, which ntfy.sh does.

## Build

    ./gradlew :app:assembleFdroidRelease

Requires JDK 21 and Android SDK 37. The upstream CI action `.github/actions/setup-build` installs both.
