# Smart Vehicle QR: Flutter app v2.3

Backend v5.1 ke saath chalta hai (API docs: backend ki `API_DOCS.md`).

## Chalane ke steps

```bash
flutter pub get
flutter run
```

Flutter 3.41 ya naya chahiye (purane project jaisa hi).

### Server ka address
`lib/app/config.dart` mein ek hi jagah:
```dart
static const String apiBase = ... defaultValue: 'http://192.168.29.157:8000/api'
```
- Local testing: apne computer ka WiFi IP (cmd mein `ipconfig`, phir IPv4 Address). Phone aur computer ek hi WiFi par hone chahiye.
- Backend aise chalao: `php artisan serve --host=0.0.0.0 --port=8000`
- Code badle bina bhi de sakte ho: `flutter run --dart-define=API_BASE=https://api.aapka-domain.com/api`

### APK banana
```bash
flutter build apk --release --dart-define=API_BASE=https://api.aapka-domain.com/api
```
APK: `build/app/outputs/flutter-apk/app-release.apk`

## Kya kya hai

| Boss ki list | App mein kahan |
|---|---|
| OTP login | Login, phir 6 box wala OTP (SMS se auto-fill), naye user se naam |
| Vehicles add | Vehicles tab ya beech wala **+** button. Number type karte hi plate preview dikhta hai |
| QR / barcode | Gaadi add karte hi QR. Sticker PDF download, naya QR, QR band karna |
| Pehle se chhapa sticker | Scanner (Vehicles tab ka icon ya + button), sticker kisi bhi gaadi se jodo |
| Expenses alag + milake | Expenses tab: "All vehicles" ya ek gaadi, category, period filter. Insights screen par donut chart, mahine ke bars, gaadi-wise split, mileage |
| Documents (dynamic) | Documents tab. Form admin ke banaye fields se khud banta hai. Expiry status, photos (private), "I've renewed it" |
| Sliding banners | Home ke upar (5 second mein slide) |
| Ad banner | Home ke beech. Admin ne ad nahi daala to jagah bhi nahi gherta |
| Dashboard statistics | Home: is mahine ka kharcha, pichhle mahine se badlav, 6 mahine ke bars, renewals, category chart |
| Profile | Photo, details, emergency contact, call allow/block, notification settings, account delete |
| Theme management | Profile, phir "Theme and colours": System/Light/Dark + 6 accent colour + amounts chhupana. Account mein save hota hai |
| Notification history | Home ki ghanti: filter, unread, swipe karke delete, QR alert mein reporter ka number aur "Call back" |
| Bottom nav bar | Home, Vehicles, **+**, Expenses, Documents |

## Folder structure
```
lib/
  app/        config, routes, theme, AppCtrl (login, theme, unread badge)
  core/       api client, local storage, push notifications, formatting
  data/       models + repo (saari API calls)
  widgets/    number plate, charts, banners, forms, common UI
  screens/    auth, shell (bottom nav), home, vehicles, scan, expenses, documents, notifications, profile
```

## Packages
Purane project wale packages + sirf 2 naye:
- `url_launcher`: banner link, call back, privacy page
- `mobile_scanner`: sticker scan

Charts aur banner slider bina package ke bane hain, aur fonts (Figtree + Barlow) app ke andar bundle hain.

Agar `flutter pub get` par `mobile_scanner` ka version error aaye to pubspec mein `mobile_scanner: any` likhkar dobara chalao.


## v2.1 mein naya

### Internet call (owner ki taraf)
- Koi QR scan karke "Call the owner" dabata hai -> is phone par **poori screen ki ringing** (app band ho tab bhi, Android). Answer / Decline.
- Answer -> mic permission -> baat (Mute, Speaker, End, timer). Caller ka number kabhi nahi aata.
- Nahi uthaya -> notification history mein "Missed call".
- Pehli baar Android 14+ par "full-screen notifications" ki permission settings mein ON karni pad sakti hai (warna ringing sirf notification jaisi aayegi).
- iPhone: abhi sirf normal notification (tap karke app kholo, ringing screen aati hai). Lock screen par WhatsApp jaisi ringing phase 2 (VoIP push / CallKit).

### Premium (Google Play subscription)
- Profile > **Premium**, Home par trial ke din, aur limit par "Part of Premium" sheet.
- Price Google Play se aata hai. Product ID wahi jo Admin > Plans mein hai.
- Test karne ke liye: Play Console mein internal testing track par upload, licence tester account se kharido. `flutter run` wale debug build mein Google Play billing kaam nahi karta jab tak same package + signing ke saath Play par upload na ho.
- iPhone par kharidna abhi band (status dikhta hai).

### Sticker wali gaadi
Web par sticker activate kiya tha (sirf number diya) -> Home par **"Complete vehicle details"** card -> brand, model, fuel, photo.

### Naye packages
`agora_rtc_engine` (call), `in_app_purchase` + `in_app_purchase_android` (subscription). `flutter pub get` chalana zaroori.


## v2.2 mein naya

### WhatsApp OTP
OTP screen batati hai code kahan gaya (WhatsApp / SMS). WhatsApp nahi hai to "No WhatsApp? Get the code by SMS".

### Rides (Google Maps)
- Home > **Start a ride**, ya **+** > Start a ride. Jagah dhoondo (ya map par dabaa kar rakho), raasta aur time dikhta hai.
- **Start ride and navigate:** Google Maps app awaaz ke saath raasta batata hai, hamari app peeche ride record karti hai (notification dikhta hai).
- **Rides** screen: mahine ki list, har ride ka map, roz ka raasta, "Different route" wali rides, note, delete.
- **Ride analysis** (graph icon): km, din-wise, kis time chalate ho, top routes, alag raaste, fuel kharcha per km.
- **Ride settings > Auto-detect rides:** 16 km/h se tez chalne par ride apne aap shuru, 4 minute ruke to save.
- Internet nahi tha to ride phone mein rehti hai, baad mein apne aap upload.

**Maps key (zaroori, warna map khaali dikhega):**
- Android: `android/local.properties` mein ek line `MAPS_API_KEY=aapki_key` (ye file git mein nahi jaati)
- iOS: `ios/Runner/Info.plist` mein `GMSApiKey` ki value
- Key kaise banani hai: backend ki `BACKEND_CHANGES.md` > "Google Maps setup"

**Play Store par:** location ka foreground service use hota hai, isliye Play Console > App content > "Foreground service permissions" mein "Location" ka reason aur ek chhota video dena padta hai. Auto-detect ke liye privacy policy mein location ka zikr zaroori hai.

**Battery:** Auto-detect ON ho to kuch phones (Xiaomi, Oppo, Vivo, Realme) app ko background mein band kar dete hain. Settings > Battery > is app ko "No restrictions" karna padta hai.

### Naye packages
`google_maps_flutter`, `geolocator`, `geocoding`. `flutter pub get` chalana zaroori.


## v2.3: Firebase Phone Auth (login)
Admin > Settings > Login OTP mein Firebase ON ho to app login ke liye Firebase se SMS bhejti hai. Android par SMS aksar apne aap pakad liya jaata hai. Fail ho to WhatsApp/SMS wala code apne aap.

Chalane se pehle (Firebase console):
- Blaze plan, Authentication > Phone ON
- Project settings > Android app mein SHA-1 + SHA-256 (debug: `cd android && ./gradlew signingReport`), phir naya `android/app/google-services.json`
- Google Cloud mein Play Integrity API ON
- iPhone ke liye: APNs key Firebase mein, aur `GoogleService-Info.plist` ka `REVERSED_CLIENT_ID` Info.plist ke URL Types mein

Naya package: `firebase_auth`.
