# Plymint for Android

Plymint helps shop owners and carpenters turn a cut list into a customer estimate. The workshop controls its materials and prices. The customer receives a WhatsApp message and does not need the app.

Choose English, Roman Urdu or اردو from the language menu. English requests English dictation. Both Urdu interfaces request Pakistani Urdu. The app remembers the choice on this phone.

<p>
  <img src="docs/english.png" width="30%" alt="Enter measurements in English">
  <img src="docs/rates.png" width="30%" alt="Review imported prices and compare job estimates">
  <img src="docs/plan.png" width="30%" alt="Sample estimate and sheet layout">
</p>

[Roman Urdu screen](docs/home.png) · [Urdu screen](docs/urdu.png)

## Try a job

1. Open **Naya kaam**. Use the menu at the top right to change language.
2. Tap **Urdu mein bolein** and say **دو دروازے چھ فٹ بائی دو فٹ**. Check the transcript before adding it. Alternatively choose **Misaal** for a two-line sample.
3. Tap the sheet to check the stock size, blade width in millimetres, edge trim, sheet price and price per cut. Labour is entered separately for each job. Keep rotation off for grain-sensitive pieces.
4. Tap **Hisaab lagayein**. Check the diagram, tap the arrows for the next sheet, and use **Cut ki tarteeb dekhein** for a cut-by-cut view. The red line marks the current cut relative to the indicated blank. Check all dimensions and material orientation before cutting.
5. Save the job on the phone, compare another sheet or review **WhatsApp ka paigham**. **WhatsApp kholein** hands a text draft to WhatsApp or WhatsApp Business. Choose a recipient and send it yourself. Copy is available if WhatsApp is unavailable.

### Sample measurements

```text
2 Darwaze 6 x 2 foot
4 Shelf 24 x 12 inch
```

With an 8 × 4 ft sheet, a 3 mm blade, no edge trim, fixed orientation, Rs 3,500 per sheet, Rs 50 per cut and Rs 500 labour, the estimate is Rs 8,000 for two sheets and ten cuts. A 10 × 5 ft sheet priced at Rs 4,600 gives an estimate of Rs 5,500 for the same parts and labour. These figures demonstrate the calculations. Use your supplier's rates.

## Import shop prices

Download [the Excel example](samples/Plymint-rates.xlsx) or [the CSV example](samples/Plymint-rates.csv). Replace the example rates with your own. The **My rates** screen also has **Save sample CSV**.

1. Enter the pieces and labour for a job in **New job**. You can also import the list before entering any measurements.
2. Choose **My rates → Import rate sheet** and select the document. The file is read locally. No account or server is needed.
3. Review the rates and job totals. With valid measurements, Plymint calculates the number of sheets, cuts and full price separately for each material. It sorts options by estimated cost and flags stock that will not fit. Check thickness, grade and availability.
4. Tap one row and choose **Save all and calculate**. With an empty job you can apply the chosen price to the next job. **Save all rates** saves the list without changing your active sheet. The app asks before replacing a matching saved rate.

| Column | Meaning |
| --- | --- |
| `Material` | Required. Include thickness or brand to distinguish similar products. |
| `Sheet_price` | Price of a full sheet in PKR. Replace this column with `Rate_per_sqft` to use a square-foot price. Include one price basis. |
| `Length_ft` and `Width_ft` | Dimensions in feet. Both default to 8 × 4 if neither is present. A `Size` column such as `8x4` or a pair of `Length_mm` and `Width_mm` columns are also supported. |
| `Per_cut` | PKR per cut. Defaults to zero. |
| `Kerf_mm` and `Trim_mm` | Blade width and trim per edge in millimetres. Defaults are 3 and 0. |

Use the first worksheet of an .xlsx file or a UTF-8 CSV. The first row contains column names. Use values only, up to 50 entries and 2 MB. Give each material and size a unique name. Each job uses one type of sheet. The labour charge belongs to the job. A square-foot rate is multiplied by the area of a full sheet and rounded to the nearest paisa. The quote charges for whole sheets, cuts and labour.

## Build and test

This repository targets Android 7.0 and newer. The project was developed with Flutter 3.41.9, Dart 3.11.5, Java 17, Android SDK 36 and NDK 28.2.13676358. Set up the [Flutter Android toolchain](https://docs.flutter.dev/platform-integration/android/setup), then run these commands in the project root.

```sh
flutter pub get
flutter analyze
flutter test
flutter run
flutter build apk --debug
```

Debug builds use `com.plymint.workshop.debug`. For a signed release, supply a private PKCS12 keystore with key alias `plymint` and the same key and store password. Set `PLYMINT_KEYSTORE` to its absolute file path and `PLYMINT_STORE_PASSWORD` in your local build environment or secret manager. Keep these values out of version control. Use the original signing key and a higher build number when shipping an update.

```sh
flutter build apk --release
```

Look in `build/app/outputs/flutter-apk/`. The release package ID is `com.plymint.workshop`. A release built without signing credentials must be signed before installation. The generated APK, signing material and local SDK paths are excluded from this repository.

## How it works

- `lib/measure.dart` handles Urdu words, regional digits, Roman Urdu and measurements in feet, inches or millimetres. Enter one named part per line. Fractions such as `30 1/2` are supported. Unrecognized lines need correction.
- `lib/planner.dart` tries alternative rectangular guillotine layouts for up to 300 pieces on one type of sheet per estimate. It accounts for blade width and edge trim, then ranks results by sheet count, cuts and leftover shape. Results are estimates. Optimality is not guaranteed. Tax, delivery and finishing are excluded.
- `lib/main.dart`, `lib/dialogs.dart`, `lib/quote.dart` and `lib/style.dart` contain Flutter screens and the interactive cutting diagram. They run directly in Flutter without a WebView.
- `lib/device.dart` and `MainActivity.kt` use a [Flutter platform channel](https://docs.flutter.dev/platform-integration/platform-channels) for Android features.
- The mobile edition focuses on quoting and workshop use. The separate web product includes desktop printing, CSV tools and a website calculator builder.

## Device features and privacy

The calculation runs on the device. Saved jobs, named rates and language preference use local Android app storage. Up to 50 named jobs and 50 named rates are supported within the storage limit. Clearing app data or uninstalling removes them. No account or payment service is required.

Dictation opens the [Android speech recognizer](https://developer.android.com/reference/android/speech/RecognizerIntent) with language `ur-PK` or `en-PK`. The installed provider controls microphone permission, language availability, recognition quality, network use and its processing of speech. Plymint does not store recordings. If speech recognition is unavailable, use the manual fields. Only explicitly saved jobs retain measurement text.

Sharing uses [Android text sharing](https://developer.android.com/training/sharing/send) directed to WhatsApp or WhatsApp Business. Plymint does not read chats, access contacts, or send messages automatically. Copy places the draft on the system clipboard.

## Phone acceptance checklist

- Switch between Urdu and Roman Urdu. Test typing and the guided fields on a narrow screen.
- Try dictation, cancel once, then repeat the sample phrase and correct the transcript.
- Save a price and a job. Reopen the app and check both entries.
- Compare an alternate sheet, return to the original estimate, then apply the alternate option.
- Open the WhatsApp draft and back out without sending. Try Copy with WhatsApp unavailable.

The automated tests use simulated Android responses for device features. Real recognition and WhatsApp availability depend on the phone.
