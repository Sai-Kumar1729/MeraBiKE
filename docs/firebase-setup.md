# Switching on MeraBiKE's cloud features

Phone sign-in (a backup of each rider's data), "Share my mileage" (the bike
rankings), and "Share how I use the app" (usage stats) all need a Firebase
project. Until `android/app/google-services.json` exists, the app runs fully
on the phone and hides all three. Nothing else in the code changes: build
the APK again once the file is in place.

## 1. Create the project

1. Go to <https://console.firebase.google.com> and choose **Create a
   project**. Name it, for example, "MeraBiKE".
2. Leave **Google Analytics** on (usage stats need it). Pick or create an
   Analytics account.

## 2. Add the Android app

1. **Project overview → Add app → Android**.
2. Package name: `com.merabike.mera_bike`.
3. Add the debug key's **SHA-1** and **SHA-256** (phone sign-in needs
   them). Get them with:

   ```
   D:\dev\jdk-17\bin\keytool -list -v -keystore %USERPROFILE%\.android\debug.keystore -alias androiddebugkey -storepass android -keypass android
   ```

4. Download `google-services.json` and put it in `android/app/`. It is
   private to this project: don't commit it to a public repository.

## 3. Sign-in methods

In **Authentication → Sign-in method**, enable:

- **Anonymous**. Riders who share their mileage without signing in get an
  anonymous id that owns their record. This is free.
- **Phone**, only if you want sign-in and backup. This needs the **Blaze**
  (pay-as-you-go) plan. The first 10 SMS a day are free, then about
  $0.07 per SMS to India (checked Nov 2026; confirm on Firebase's pricing
  page).

## 4. Firestore

1. **Firestore Database → Create database**, production mode. For Indian
   riders, choose the location `asia-south1` (Mumbai).
2. **Rules** tab: paste `firebase/firestore.rules` and **Publish**.
3. **Indexes** tab → **Composite** → **Create index**:
   - collection `community`;
   - fields `model` (Ascending), then `ranks` (Ascending);
   - query scope Collection.

   This is `firebase/firestore.indexes.json`. If you skip it, the
   rankings screen says "The rankings are not set up yet". The Firebase
   error in the logs also links to creating the index.

## 5. Build and check

Build the APK as usual. Then:

- Settings shows **Sharing and privacy** (and **Account**, if phone sign-in
  is on).
- Turn on **Share my mileage** with a name. A document appears under
  **Firestore → community**, named by the rider's id.
- Turn on **Share how I use the app**. Events show in **Analytics → Realtime**
  (or **DebugView**) within minutes.
- On a new install, tap **Allow** on "Please allow MeraBiKE to collect your
  logs" (or turn on **Help improve MeraBiKE** in Sharing and privacy). A
  document appears under **Firestore → riderLogs** (v4.1.4).
- **Settings → Send feedback**: a document appears under **Firestore →
  feedback**.

## Where to find the data

- **Riders' names and mileage:** Firestore → `community`. Each document is
  one rider: their chosen name, bike model, current range, fuel measured,
  and up to 30 results by month.
- **Riders' logs (v4.1.4):** Firestore → `riderLogs`. One document per
  rider who tapped Allow: name, city, bike model, app version, refuel
  count, current mileage range, and `log`: their whole log (bike, refuels,
  odometer readings, services, care) as backup JSON. It never includes
  the phone number, the number plate or a location.
- **Feedback (v4.1.4):** Firestore → `feedback`, one document per message,
  with the rider's name, bike, app version and their id.
- **Usage:** Analytics → Events (tab_opened, refuel_logged, result_shown,
  care_logged, service_logged, reminders_saved, card_shared,
  rankings_opened, feedback_sent, app_problem).

## Before publishing on the Play Store

- **Privacy policy:** a public page saying what is collected (above), why
  (rankings, leaderboard announcements, improving the app), that it is
  optional, and how to delete it (Settings → Sharing and privacy → Delete
  what I've shared). Google Play requires one, and India's Digital
  Personal Data Protection Act expects this notice.
- **Data safety form:** declare the following, all optional:
  - name;
  - approximate location: the city the rider picks (v4.1.4);
  - app activity (usage), and the rider's logs (v4.1.4);
  - feedback messages (v4.1.4);
  - app info and performance (problems);
  - "other" for mileage;
  - the phone number, if sign-in is on.
- Riders who ask for deletion of usage data already sent can be removed in
  Google Analytics (**Admin → Data deletion requests**).
