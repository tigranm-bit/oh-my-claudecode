# SnapRescue

SnapRescue helps you **find, organize, and copy to safety the photos and videos
that are already reachable on your own device**. It is a media *finder and
mover*, not a forensic undelete tool.

It works entirely **offline**, only on **your own device's media**, and it makes
**no promises it cannot keep**.

---

## §7 — Honest Scope (what SnapRescue does and does NOT do)

This list is the product's honesty contract. The UI copy, the store listing, and
the code all conform to it.

1. **No raw undelete or data carving.** SnapRescue does not read the raw disk,
   scan free blocks, or reconstruct files from deleted sectors. If the operating
   system no longer has a reference to a file, SnapRescue cannot bring it back.
2. **"Recovery" means four concrete, honest things:**
   - Restoring items from the **OS trash / Recently Deleted** bucket (Android
     11+), with the system's own consent dialog.
   - Surfacing media still present in **app-accessible storage and caches**.
   - Surfacing media in **folders you explicitly grant** (via the system file
     picker).
   - **Copying any of the above to a safe location** (gallery, a folder you
     choose, or the share sheet).
3. **iOS trash is not app-accessible.** Apple does not expose the "Recently
   Deleted" album to third-party apps. On iOS, SnapRescue shows an empty trash
   list and **guides you to Photos ▸ Albums ▸ Recently Deleted** to restore items
   yourself. It never fabricates a trash list.
4. **It cannot see other apps' private data.** Android and iOS sandbox each
   app's storage. SnapRescue only reads the shared media store, the OS trash, its
   own accessible caches, and folders you grant. It never touches
   `/data/data`, another app's sandbox, or anything requiring root.
5. **No success guarantees.** Whether an item is recoverable depends entirely on
   whether the OS still holds a reference to it. SnapRescue reports honestly and
   promises nothing.
6. **No root, no jailbreak, no upsell to either.** SnapRescue does not request,
   require, suggest, or benefit from rooting or jailbreaking your device.
7. **Fully offline. No network, no analytics, no uploads.** Your media never
   leaves the device. The Android build does not even declare the `INTERNET`
   permission. There is no telemetry and no account.

### Permissions we deliberately do NOT request

- `MANAGE_EXTERNAL_STORAGE` ("All files access") — never.
- `WRITE_EXTERNAL_STORAGE` — never.

We request only **scoped media read** (`READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`,
and Android 14 "Selected photos"). `MANAGE_MEDIA` is **optional** and only used
to smooth trash/restore flows for users who opt in — the app is fully functional
without it.

---

## Architecture (foundation layer)

```
lib/
  models/
    recoverable_item.dart   # media item; exactly one of assetId/filePath
    scan_progress.dart      # ScanStage + streamed progress
    scan_filter.dart        # type/source/date/deletedOnly + sort
    scan_config.dart        # enabled sources + user folders + media types
    recovery_result.dart    # RecoveryResult / BatchResult / RecoveryDestination
  services/
    permission_service.dart    # scoped media permission gating
    media_repository.dart      # ONLY class touching photo_manager / io / channel;
                               # sweepDirectory enforces a path whitelist
    scan_service.dart          # discrete, cancellable scan pipeline
    recovery_service.dart      # trash restore / save / export / share
    android_trash_channel.dart # MethodChannel 'snap_rescue/trash'
    providers.dart             # Riverpod providers for the UI layer
android/app/src/main/
    AndroidManifest.xml
    kotlin/com/snaprescue/app/MainActivity.kt
    kotlin/com/snaprescue/app/TrashQueryHandler.kt
ios/Runner/Info.plist
```

The scan pipeline runs discrete, cancellable stages and streams
`ScanProgress`: `permissionGate → galleryIndex → trashQuery → cacheSweep →
userFolderSweep → consolidate → thumbnails → done`.

`MediaRepository.sweepDirectory` throws `DirectoryNotAllowedException` for any
path outside the whitelist (app-owned `path_provider` directories plus
user-granted folders). There is no code path that reads `/data/data`, other
packages' `Android/data`, or any `su`/root binary.

---

## Requirements

- Flutter **3.22+** / Dart **3.4+**
- Android: **minSdk 26**, **targetSdk 34**
- iOS: **14.0+**

## Build & run

### Common

```bash
flutter pub get
flutter analyze
flutter test
```

### Android

```bash
# Debug on a connected device/emulator
flutter run -d android

# Release APK
flutter build apk --release

# Release App Bundle
flutter build appbundle --release
```

Notes:
- The MethodChannel `snap_rescue/trash` is wired in `MainActivity.kt` and backed
  by `TrashQueryHandler.kt`, which uses only the public MediaStore trash APIs.
- Trash query/restore requires Android 11+ (API 30). On older devices the trash
  list is empty and the UI explains why.

### iOS

```bash
cd ios && pod install && cd ..

# Debug on a connected device/simulator
flutter run -d ios

# Release build
flutter build ipa --release
```

Notes:
- iOS has **no app-accessible trash**. Restore-from-trash returns a typed
  failure with guidance to the Photos app.
- Photo library usage strings live in `ios/Runner/Info.plist` and make no
  "recover permanently deleted" claims.

---

## Privacy

SnapRescue is offline by design. No network permission, no analytics SDK, no
uploads, no account. All processing happens on-device.
