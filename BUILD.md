# Building Hisaab

## What you need

- **Android Studio** Ladybug (2024.2) or newer
- **JDK 17** — bundled with Android Studio; no separate install needed
- An Android phone on **Android 8.0 (API 26)** or newer, or an emulator

Everything else is downloaded by Gradle on the first sync.

## First build

1. **Open the project.** Android Studio → *Open* → select the `hisaab` folder
   (the one containing `settings.gradle.kts`). Do not open the `app` folder.

2. **Let it sync.** The first sync downloads Gradle, the Android Gradle Plugin,
   Compose, Room and the rest. On a reasonable connection this takes a few
   minutes. If Studio offers to upgrade the Android Gradle Plugin you can
   accept, but the pinned versions in `gradle/libs.versions.toml` are a
   known-good set — if an upgrade breaks the build, revert it.

3. **If Studio says the Gradle wrapper is missing**, run this once in the
   project folder, then sync again:

   ```
   gradle wrapper --gradle-version 8.9
   ```

   Android Studio bundles Gradle, so the `gradle` command is available from its
   built-in terminal. Alternatively: *File → Settings → Build → Gradle → Use
   Gradle from: 'gradle-wrapper.properties' file*.

4. **Run it.** Pick your device in the toolbar and press Run. The debug build
   installs as `com.hisaab.app.debug`, so it can sit alongside a release build.

## Building an APK to keep

**Debug APK** — easiest, installs on your own phone:

```
./gradlew assembleDebug
```

Output: `app/build/outputs/apk/debug/app-debug.apk`

Copy it to your phone and open it. You will need to allow installing from
unknown sources once.

**Release APK** — smaller, needs a signing key:

1. *Build → Generate Signed App Bundle / APK → APK*
2. *Create new…* for the keystore. **Keep the keystore file and its password.**
   Lose them and you cannot update the app on that phone without uninstalling
   it first, which deletes the database.
3. Choose `release`, finish.

## Running the tests

```
./gradlew test
```

This runs the unit tests in `app/src/test/`, which cover the financial rules:
money arithmetic and Pakistani number grouping, date keys and month boundaries,
daily averages and projections, the 70/90/100 budget thresholds, carry-over,
needs-versus-wants, the health score, recurrence with month-end clamping and
catch-up, duplicate fingerprints, CSV parsing and the voice parser.

They need no device and take a few seconds. If you change a calculation, these
are what tell you whether you broke it.

## Troubleshooting

**"Unsupported class file major version" or other JDK errors**
*File → Settings → Build → Build Tools → Gradle → Gradle JDK* → choose the
bundled JDK 17 (`jbr-17`).

**KSP version mismatch**
`ksp` in `libs.versions.toml` must match the Kotlin version: the part before the
dash is the Kotlin version it was built against. If you bump Kotlin, bump KSP to
the matching release.

**Compose compiler errors after a Kotlin upgrade**
From Kotlin 2.0 the Compose compiler ships with Kotlin itself, via the
`org.jetbrains.kotlin.plugin.compose` plugin. Its version must equal the Kotlin
version — both read from `kotlin` in the version catalog, so they cannot drift.

**Build succeeds, app crashes on launch after a schema change**
That is deliberate. `fallbackToDestructiveMigration()` is not used anywhere, so
a missing migration crashes loudly instead of silently deleting your data. Write
the migration in `data/local/Migrations.kt` and add it to `ALL`.

## Changing the app's identity

| What | Where |
|---|---|
| App name | `app/src/main/res/values/strings.xml` → `app_name` |
| Package / application id | `namespace` and `applicationId` in `app/build.gradle.kts`, then refactor the `com.hisaab.app` package |
| Icon | `res/drawable/ic_launcher_foreground.xml` and `ic_launcher_background.xml` |
| Currency symbol | Settings in the app, or the default in `SettingsRepository` |
| Brand font | drop a `.ttf` into `res/font/` and set `appFontFamily` in `ui/theme/Type.kt` |
