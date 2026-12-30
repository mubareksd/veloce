# Veloce

A lightweight Flutter map app for finding fuel stations, EV chargers, parking
and car washes. Places come from OpenStreetMap, and the app starts in Addis
Ababa.

## Features

- Live places from OpenStreetMap through the Overpass API, with an offline cache
- Light, dark and satellite map layers
- Filters by place type, and search by place or address
- Your position, heading and (on Android) speed
- Driving routes with GraphHopper
- English, Amharic, Arabic, Afar, Oromo, Somali and Tigrinya

## Getting started

The Flutter version is pinned in `.fvmrc`. With [FVM](https://fvm.app):

```sh
fvm install
fvm flutter pub get
fvm flutter run --dart-define=GRAPHHOPPER_API_KEY=your_key
```

The key is only needed for routes. You can get one from
[GraphHopper](https://www.graphhopper.com). It ends up inside the built app, so
restrict it before you publish.

For Firebase on Android, put your own `google-services.json` in `android/app/`.
The file is ignored by git, and the app builds without it.

## Platform support

The offline cache works on Android, iOS and macOS. On other platforms, places
load from the network every time. Address search uses the geocoder built into
Android, iOS and macOS.

## Development

```sh
fvm flutter analyze
fvm flutter test
fvm dart format lib test
```

To check commits as you make them, turn on the shared Git hooks:

```sh
git config core.hooksPath hooks
```

Text lives in `lib/core/l10n/arb`. Add new keys to `app_en.arb` first. Any
language that is missing a key falls back to English.

See [ARCHITECTURE.md](ARCHITECTURE.md) for how the code is organized.

## Credits

Map data © [OpenStreetMap](https://www.openstreetmap.org/copyright)
contributors. Map tiles © [CARTO](https://carto.com/attributions) and Esri.
