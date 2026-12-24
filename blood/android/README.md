# TDrive Blood on Android

The Blood desktop shell in `packages/tdrive_ui` is responsive. Windows narrower
than 720 logical points automatically use the mobile layout: a compact top bar,
a full-width search field, touch-sized 62-point rows, a two-column photo grid,
an Activity tab, Settings, and a bottom tab bar.

## Host

Android uses `ui.android.Surface` from Blood's `ui.android` package, which
expects a `libtdrive.so` Blood `cdylib` implementing the `AndroidApp.h` ABI:

- `blood_android_open`
- `blood_android_close`
- `blood_android_event`
- `blood_android_snapshot`

The C23 `ANativeActivity` host lives beside the package at
`.blood/pkgs/<ui.android>/host/`. It handles the Vulkan surface, Choreographer,
input queue, soft keyboard, and accessibility bridge. `AndroidManifest.xml` in
this directory launches `android.app.NativeActivity` with
`android:hasCode="false"`.

## Build

Set up the Android NDK (API 28 or newer) and then run:

```sh
# Compile the ui.android C host for arm64 (or pass ARCH=x86_64).
./blood/android/build-host.sh

# Compile the Blood ABI library with the NDK clang. The Android entry must
# export the four blood_android_* functions from ui.android's AndroidApp.h.
# Use the same NDK target triple as the host:
aarch64-linux-android28-clang ...
```

The `build-host.sh` script locates the fetched `ui.android` package and the NDK,
compiles every host translation unit to `blood/android/build/<abi>/`, and prints
the remaining Blood cdylib command. The final APK is assembled with `aapt2`,
`zipalign`, and `apksigner`; the `@android:style/Theme.DeviceDefault.NoActionBar`
theme keeps the app edge-to-edge with the mobile shell's own safe-area padding.

## Verification

The mobile UI is covered by `blood test`:

- `draws the mobile shell and gallery without trapping` renders the 412×915
  phone viewport in the explorer, Gallery, and Settings states.

Cross-compiling the full APK requires the Android SDK and NDK, which are not
installed in this build container. The Blood code, host script, manifest, and
mobile tests are in place for a host with the NDK.
