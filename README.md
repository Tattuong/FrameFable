# FrameFable

![Android preview](docs/preview.png)

Select a frame and tap its photo button to open the Android system document picker. Each slot remembers its URI and crop locally. The sample coastal image is used in slots without a custom photo. A moved or inaccessible source needs to be selected again. Reset collage clears the working layout and releases persisted access to its images.

Choose among six square layouts, adjust spacing, pinch to zoom, drag to crop and rotate or desaturate individual photos. Swap with the next frame. Undo recent edits within the session. Replacing a custom image releases unused access and clears undo history. The export sheet saves a flattened square PNG without selection controls. Original photos are unchanged.

Each distinct exported custom layout earns coins once. Confetti is a speckled background. Tools add rounded corners, a date stamp and a 3000 px export instead of the default 1800 px. Export size is independent of original photo resolution.

## Local development

Run `flutter pub get`, `dart analyze` and `flutter test` from this project. Use `flutter run` with an Android device. The English UI runs independently of the network and stores data in a local Hive box. Deleting app storage or uninstalling erases it. No account, private server, analytics or advertising is required.

## Shop

Earn 2 coins per eligible action, up to 40 rewards per day, plus a daily gift of 10. Double rewards applies to earned coins and gifts. Purchased items apply immediately. Use the same control to disable an item and apply it again for free. Reset appearance restores default colors, background and skin. Tool toggles are independent.

The ten coin packs and one permanent skin in `iap_config/iap_products.json` require Play configuration. The local `iap_config/N341.json` is a disabled deployment template. The assigned endpoint https://api2.blwsmartware.net/N341.json controls billing access. Failures and disabled billing leave local features available. See [RELEASE.md](RELEASE.md) for endpoint replacement, signing, client-side purchase limitations and Play testing.

Launcher artwork and store icon are available in `assets/logo.png` and `docs/play-icon.png`. Original generation prompts are in `docs/artwork.txt`. Keep the upload keystore and key properties outside source distribution.

