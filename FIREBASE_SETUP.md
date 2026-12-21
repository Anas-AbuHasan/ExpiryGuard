# 🔧 Firebase Setup Guide – ExpiryGuard

This guide explains how to connect ExpiryGuard to a Firebase project.

---

## Prerequisites

| Tool | Version | Install |
|---|---|---|
| Flutter SDK | ≥ 3.35 | [flutter.dev/docs/get-started](https://flutter.dev/docs/get-started/install) |
| Node.js | ≥ 18 | [nodejs.org](https://nodejs.org/) |
| Firebase CLI | ≥ 13 | `npm install -g firebase-tools` |
| FlutterFire CLI | latest | `dart pub global activate flutterfire_cli` |

---

## Step 1 – Create a Firebase Project

1. Go to [console.firebase.google.com](https://console.firebase.google.com/).
2. Click **Add project** → name it (e.g. `expiryguard-prod`).
3. Disable Google Analytics (optional; the app doesn't use it).
4. Wait for the project to be created.

---

## Step 2 – Enable Firebase Services

### Authentication
1. In the Firebase console, open **Authentication** → **Sign-in method**.
2. Enable **Email/Password** provider.

### Cloud Firestore
1. Open **Firestore Database** → **Create database**.
2. Choose **Start in production mode** (we deploy our own rules).
3. Select the region closest to your users (e.g. `europe-west1`).

### Firebase Cloud Messaging *(optional – for push notifications)*
1. FCM is enabled by default in every Firebase project.
2. For **Android**, download `google-services.json` (done automatically by `flutterfire configure`).
3. For **iOS**, upload your APNs key/certificate under **Project settings → Cloud Messaging → Apple app configuration**.
4. For **Web**, generate a VAPID key pair under **Project settings → Cloud Messaging → Web configuration**.

### Firebase Storage *(for product images)*
1. Open **Storage** in the Firebase console → **Get started**.
2. Choose **Start in production mode** (we deploy our own rules from `storage.rules`).
3. Select the same region as Firestore.

---

## Step 3 – Connect Flutter to Firebase

Run the following commands from the project root:

```bash
# Log in to Firebase (browser opens)
firebase login

# Configure platforms automatically
flutterfire configure
```

`flutterfire configure` will:
- Ask you to select your Firebase project.
- Ask which platforms to enable (select **Android, iOS, Web**).
- Generate / overwrite `lib/firebase_options.dart` with the real configuration.
- Create `google-services.json` (Android) and `GoogleService-Info.plist` (iOS).

> **Important:** After this step the placeholder `lib/firebase_options.dart` is replaced.
> The app will no longer show the "Firebase setup required" screen.

---

## Step 4 – Deploy Security Rules & Indexes

```bash
firebase deploy --only firestore:rules
firebase deploy --only firestore:indexes
firebase deploy --only storage
```

This deploys:
- Firestore rules from `firestore.rules`
- Composite indexes from `firestore.indexes.json`
- Storage rules from `storage.rules`

---

## Step 5 – Run the App

```bash
# Web
flutter run -d chrome

# Android (emulator or device)
flutter run

# iOS (macOS only)
flutter run -d ios
```

---

## Local Development with Firebase Emulators

You can develop without a live Firebase project by using the emulator suite:

```bash
# Start emulators (Auth + Firestore + Storage)
firebase emulators:start --project demo-expiryguard

# In a separate terminal, run Flutter pointing to the emulators
flutter run -d chrome --dart-define=USE_EMULATOR=true
```

For an Android virtual device, run the unified app with the same emulator flag.
Android virtual devices reach the host using `10.0.2.2`.

```bash
flutter run --dart-define=USE_EMULATOR=true
```

The unified app uses one Firebase project for all three roles. Deploy the
Firestore rules to enable household accounts and shared lists. Product photos
use the project's Firebase Storage bucket.

The emulator UI is available at [http://localhost:4000](http://localhost:4000).

If you're running the emulators on a different machine or IP:

```bash
flutter run -d chrome --dart-define=USE_EMULATOR=true --dart-define=EMULATOR_HOST=192.168.1.100
```

> **Note:** Emulator data is ephemeral by default. Add `--export-on-exit=./emulator-data` and
> `--import=./emulator-data` to the `firebase emulators:start` command to persist it.

---

## Notifications for new products

The store workspace shows a live alert when a supplier adds a product for that store.
To send device notifications while the workspace is closed, deploy the Firestore
trigger from the project root. Firebase Cloud Functions requires the Blaze plan.

```sh
firebase deploy --only functions:notifyStoreOfNewProduct
```

On an active store account, open the profile, enable device notifications and
grant system permission. The function reads the receiving store account's FCM
tokens when a batch is created. Its server-only Firestore claim prevents repeat
sends for the same creation event. If the function stops after claiming an event,
the send may be missed to avoid submitting an uncertain send twice. Verify real
delivery on a registered Android or iOS device after deployment. iOS also
requires the Push Notifications capability, a matching provisioning profile,
and APNs credentials in Firebase. For browser push, configure the project's public
Web Push certificate key in Firebase Cloud Messaging, then build with:

```sh
flutter build web --dart-define=FCM_WEB_VAPID_KEY=YOUR_PUBLIC_VAPID_KEY
```

Serve the web build over HTTPS or localhost.

## Product image access

New batches store an object path, and the app reads image bytes with the user's
Firebase session. The Storage rules use the batch's supplier and destination
store IDs and the caller's active profile. On a deployed bucket, enable the
Storage-to-Firestore rules permission and configure bucket CORS for the web
app's allowed origins and GET requests. The local Storage emulator handles
these requests for local testing.

When adding a batch, the app writes the batch first and attaches the image
after upload. A failed image attachment leaves the batch available for editing.
Deletion marks the batch first, clears its Storage folder, then deletes its
Firestore document. A failed cleanup leaves the batch available for retrying
deletion. Existing Firebase image URLs are read as object references, with
their download tokens discarded by the app.

Previously distributed Firebase download URLs can still grant access until
their tokens are revoked by a bucket administrator. For existing records,
convert `imageUrl` to `imagePath` and remove the obsolete URL from Firestore
when you revoke the old tokens. Storage rules gate authenticated reads.
Firebase Storage can still expose bearer URLs to authorized clients that
explicitly request a download URL. Enforcing session-only access against
deliberate link sharing requires a tokenless private Storage endpoint.

## Account deactivation

An administrator sets `users/{uid}.isActive` to `false` to block the account's
Firestore and Storage operations. The user can still read their own profile so
the app can detect deactivation and sign them out. The only user-editable
profile fields are `fullName` and `fcmTokens`. Administrators can also disable
the account in Firebase Authentication to block sign-in at the identity layer.

## Local regression tests

Use Java, the Firebase CLI, Node.js, and installed Chrome. The browser test
targets the demo project on localhost and uses a 390 × 844 Arabic viewport.
`CHROME_BIN` can point to a different Chromium executable.

```sh
npm ci --prefix functions
npm ci --prefix test/firebase
flutter build web --dart-define=USE_EMULATOR=true --no-web-resources-cdn --output build/web-emulator
firebase emulators:exec --only auth,firestore,storage --project demo-expiryguard "npm --prefix test/firebase test && npm --prefix test/firebase run test:mobile"
```

The push test uses Firestore Emulator and a substitute for the FCM transport.

---

## Firestore Composite Indexes

The file `firestore.indexes.json` defines the following indexes. They are deployed automatically
with `firebase deploy --only firestore:indexes`.

| Collection | Fields | Purpose |
|---|---|---|
| `productBatches` | `storeId` ↑, `expiryDate` ↑ | Store dashboard sorted by expiry |
| `productBatches` | `supplierId` ↑, `expiryDate` ↑ | Supplier products sorted by expiry |
| `productBatches` | `storeId` ↑, `createdAt` ↓ | Store: latest batches |
| `productBatches` | `supplierId` ↑, `createdAt` ↓ | Supplier: latest batches |
| `supplierStores` | `storeId` ↑, `linkedAt` ↑ | Store: connected suppliers |
| `supplierStores` | `supplierId` ↑, `linkedAt` ↑ | Supplier: connected stores |

---

## Troubleshooting

| Problem | Solution |
|---|---|
| App shows "Firebase setup required" | Run `flutterfire configure` to generate `firebase_options.dart` |
| `PERMISSION_DENIED` errors | Deploy security rules: `firebase deploy --only firestore:rules` |
| Missing index error in console | Deploy indexes: `firebase deploy --only firestore:indexes`, or click the link in the error |
| Push notifications not received | Check that the FCM server function is deployed and the device token is saved in `users/{uid}.fcmTokens` |
| Emulator connection refused | Ensure emulators are running and `USE_EMULATOR=true` is passed |
| Product images not uploading | Ensure Firebase Storage is enabled and `storage.rules` are deployed |
