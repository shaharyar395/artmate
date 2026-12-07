# iOS setup for Sketchmate (instructions for you / Cursor)

The Dart code in `lib/` already works on iOS. What's missing is the `ios/` Xcode project and its settings.
Do these steps **in the existing project**. Don't delete or replace anything else.

## 1. Create the ios folder (works on Windows too)
```bash
flutter create --platforms ios .
```
This only adds `ios/` (Runner.xcodeproj, Info.plist, AppDelegate, …). It does not touch `lib/`, `android/` or `pubspec.yaml`.

## 2. Bundle ID
Pick the iOS bundle ID (it can match Android: `com.mob.sketchmate.app.artworkout.learn.how.to.draw.drawing.draw.drawing.paint`).
In `ios/Runner.xcodeproj/project.pbxproj`, replace every `PRODUCT_BUNDLE_IDENTIFIER = ...;` for the Runner target (Debug, Release, Profile) with that ID. Leave the RunnerTests target as `<ID>.RunnerTests`.

## 3. ios/Runner/Info.plist: add inside the top `<dict>`
```xml
<key>CFBundleDisplayName</key>
<string>Sketchmate</string>
<key>NSPhotoLibraryAddUsageDescription</key>
<string>Save your drawings to Photos.</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>Save your drawings to Photos.</string>
<key>UISupportedInterfaceOrientations</key>
<array><string>UIInterfaceOrientationPortrait</string></array>
<key>LSApplicationQueriesSchemes</key>
<array><string>https</string><string>mailto</string><string>itms-apps</string></array>
```
If `CFBundleDisplayName` already exists, change its value instead of adding a second one.

**If the project uses AdMob (`google_mobile_ads`)**, also add (use the **iOS** AdMob App ID from the AdMob console, not the Android one):
```xml
<key>GADApplicationIdentifier</key>
<string>ca-app-pub-XXXXXXXXXXXXXXXX~YYYYYYYYYY</string>
<key>NSUserTrackingUsageDescription</key>
<string>This identifier will be used to deliver ads that fit you better.</string>
<key>SKAdNetworkItems</key>
<array>
  <dict><key>SKAdNetworkIdentifier</key><string>cstr6suwn9.skadnetwork</string></dict>
</array>
```
(Google's full SKAdNetwork list is in the AdMob iOS docs; add all of them.)

## 4. Podfile (ios/Podfile)
Firebase needs iOS 13+. At the top:
```ruby
platform :ios, '13.0'
```
Inside `post_install do |installer|`, in the `installer.pods_project.targets.each do |target|` loop, add:
```ruby
target.build_configurations.each do |config|
  config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '13.0'
  config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] ||= ['$(inherited)', 'PERMISSION_NOTIFICATIONS=1']
end
```
(`PERMISSION_NOTIFICATIONS=1` is for permission_handler, which asks for notification permission.)

## 5. Firebase for iOS
1. Firebase console → project **artmate-photo-sketch** → Add app → **iOS** → use the same bundle ID as in step 2.
2. Download **GoogleService-Info.plist** and put it at `ios/Runner/GoogleService-Info.plist`.
3. On the Mac, open `ios/Runner.xcworkspace` in Xcode, right-click Runner → *Add Files to "Runner"…* → add that plist (tick "Copy items if needed", target Runner). If it isn't added to the target, Firebase won't find it.

## 6. Premium (App Store)
In App Store Connect, create auto-renewable subscriptions with IDs `premium_yearly` and `premium_weekly` (same as `AppConfig`).

## 7. Build (Mac only)
```bash
flutter pub get
cd ios && pod install && cd ..
flutter run          # or: flutter build ipa
```
In Xcode → Runner → Signing & Capabilities, choose your Apple Developer team. Add the **In-App Purchase** capability.
