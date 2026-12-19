# Release signing (before the pilot)

Until now every APK was signed with this laptop's debug key. Play Store
won't accept that, and riders can't move from a debug-signed app to a
properly signed one without uninstalling (and losing their data). So create
the release key before anyone else installs MeraBiKE.

## 1. Create the key (once, by the owner)

Run this in the project folder (`!` in Claude Code runs it in the session;
choose your own passwords when asked):

```
D:\dev\jdk-17\bin\keytool -genkeypair -v -keystore D:\Projects\MeraBiKE\android\merabike-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias merabike
```

Then create `android/key.properties`:

```
storeFile=merabike-release.jks
storePassword=<your store password>
keyAlias=merabike
keyPassword=<your key password>
```

Both files are git-ignored (`android/.gitignore`). **Back them up
somewhere safe, off this laptop** (a password manager or an encrypted
drive). If the key is lost, the app can't be updated: with Play App
Signing, Google holds the app's signing key and this one is only the
upload key, which Google can reset; without Play, a lost key means a new
app.

## 2. Tell Firebase

Phone sign-in only works from apps whose fingerprint Firebase knows. Get
the new SHA-1 and SHA-256:

```
D:\dev\jdk-17\bin\keytool -list -v -keystore D:\Projects\MeraBiKE\android\merabike-release.jks -alias merabike
```

and add both in the Firebase console → Project settings → Your apps →
Android → Add fingerprint. Keep the debug ones too.

## 3. Your own phone

Your phone has the debug-signed app. The first release-signed APK won't
install over it:

1. In the app: Settings → Advanced → Save a backup file.
2. Uninstall MeraBiKE, install the new APK.
3. Settings → Advanced → Open a backup file (or sign in to restore from
   your account).

From then on, every build is release-signed and installs over the last.

## 4. Builds

With `android/key.properties` present, `flutter build apk --release` and
`flutter build appbundle` sign with the release key automatically. For
Play, upload the app bundle (`build/app/outputs/bundle/release/app-release.aab`):
Play then delivers the right 32- or 64-bit code to each phone.
