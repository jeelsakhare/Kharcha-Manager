# Kharcha Manager (Flutter, Android)

## Features
- Amount daalte hi niche category dropdown aata hai (+ naya category add option)
- Month-wise list, date-wise grouping, edit (tap) / delete (long-press)
- Dashboard: month / year / poora saal, category-wise pie, month-on-month bar graph, year-wise total
- Month-wise PDF + Excel download (save ya share)
- Purana data PDF / Excel / CSV se import (preview ke baad add, duplicates skip)

## APK banane ke 2 tarike

### Tarika 1: GitHub se (laptop pe kuch install nahi karna)
1. github.com pe free account banao, naya repository banao.
2. Is folder ki saari files (lib, pubspec.yaml, .github, README.md) upload karo.
3. Repository me Actions tab -> "Build APK" -> Run workflow.
4. 5-8 min baad run ke andar Artifacts me `kharcha-apk` download karo, zip kholo, `app-release.apk` phone me install karo.

### Tarika 2: Apne computer pe
1. Flutter SDK + Android Studio install karo (https://docs.flutter.dev/get-started/install)
2. Terminal me is folder ke andar:
   flutter create --platforms=android --project-name kharcha_manager --org com.kharcha .
   flutter pub get
   flutter build apk --release
3. APK: build/app/outputs/flutter-apk/app-release.apk
