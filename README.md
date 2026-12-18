# Smart Edit Studio

A Flutter Android starter project combining practical PDF utilities and photo tools.

## Included features

### PDF
- Open and view a PDF.
- Merge multiple PDFs.
- Rotate all pages by 90 degrees.
- Add a simple text watermark to every page.
- Create a PDF from multiple selected photos.
- Share the selected PDF.

### Photos
- Select an image from the gallery.
- Local enhancement (contrast, colour and sharpening filter).
- Compress an image.
- Remove background through the remove.bg API.
- Optional AI enhancement and deblur endpoints configured by the user.
- Export/share processed images.

## Important limitations

- This is source code, not a prebuilt APK. It must be compiled and tested with the Flutter/Android toolchain.
- Local enhancement is a conventional image filter, not a generative AI restoration model. It cannot recover detail that is absent from a blurry original.
- Background removal needs a valid remove.bg API key and may incur usage charges or have free-tier limits. Read the provider's current terms and pricing before use.
- AI upscale/deblur requires an HTTP endpoint that accepts `multipart/form-data` with a `file` field and returns image bytes (`image/png` or `image/jpeg`). Configure the endpoint and optional bearer token in Settings. Do not publish private keys in source code.
- PDF features are basic utilities, not a full Acrobat-style editor. Test complex PDFs, forms, embedded fonts, password-protected files and very large documents before release.
- No software can guarantee zero bugs or perfect results for every input. Run device testing and resolve all build warnings/errors before publishing.

## Requirements

- Flutter stable SDK (Dart 3.4 or newer; use the latest stable Flutter release).
- Android Studio with Android SDK and platform tools.
- A physical Android device or emulator for testing.

## Create the Android project files

1. Install Flutter and Android Studio. In a terminal, run `flutter doctor` and fix any Android toolchain issues.
2. Extract this ZIP.
3. Open a terminal inside the extracted `smart_edit_studio` folder.
4. Generate the Android platform wrapper:

```bash
flutter create --platforms=android --org com.afzal.smartedit .
```

5. Fetch dependencies and check the project:

```bash
flutter pub get
flutter analyze
flutter test
```

6. Open the folder in Android Studio, allow Gradle sync, connect a phone with USB debugging enabled (or start an emulator), then run:

```bash
flutter run
```

## Build a release APK

For a single APK that includes supported Android CPU architectures:

```bash
flutter build apk --release
```

The output is:

`build/app/outputs/flutter-apk/app-release.apk`

For smaller architecture-specific APKs:

```bash
flutter build apk --release --split-per-abi
```

Keep the signing keystore and passwords private and backed up. Before distributing updates, use the same signing key. Do not upload a debug APK as a public release. Test the release APK on real devices and scan it before distribution.

## Uptodown publishing checklist

1. Register in Uptodown's Developers Console: https://developer.uptodown.com/ . The developer publishing service is free according to Uptodown's help center.
2. Select **Add new app** in the Apps section.
3. Upload `app-release.apk` (or a suitable split APK package if their submission workflow accepts it).
4. Complete the app name, category, package name, author, age rating, distribution model, license, and app descriptions.
5. Prepare a square PNG icon (at least 256x256 recommended), quality screenshots, and a 1024x500 promotional banner.
6. Submit for review. Publication is subject to Uptodown's editorial and quality checks; submission does not guarantee acceptance.

Official guidance:
- https://support.uptodown.com/hc/en-us/articles/4424141383181-Basic-guide-to-register-and-publish-apps-on-Uptodown
- https://support.uptodown.com/hc/en-us/articles/360053260491-How-to-publish-an-app-on-Uptodown
- https://support.uptodown.com/hc/en-us/articles/360052792972-Uptodown-s-app-publication-criteria
- Flutter Android release guide: https://docs.flutter.dev/deployment/android

## Before public release

- Replace the example application identity and confirm your final package ID.
- Add a privacy policy explaining image processing, API providers, retention and user rights.
- Verify provider terms, API costs, data handling and consent for uploaded photos.
- Add robust limits for image size, request timeouts, retries and server-side rate limiting if you operate an AI endpoint.
- Test on multiple Android versions, screen sizes, low-memory devices and large/corrupt PDFs.
- Ensure your app icon, screenshots, description and functionality accurately represent the submitted build.
