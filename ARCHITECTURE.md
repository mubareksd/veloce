# Clean Architecture Structure

## File Organization

```
lib/
├── main.dart            # App setup: theme, languages, responsive layout
├── core/
│   ├── constants/       # Map defaults, tile URLs, credits
│   ├── l10n/            # Translations (arb files, generated code)
│   ├── localizations/   # Flutter's own texts for languages it does not ship
│   └── services/        # Dependency injection and location access
├── domain/
│   ├── entities/        # AmenityMarker, AmenitySearchBounds, RouteResult
│   └── repositories/    # Interfaces
├── data/
│   ├── datasources/     # Overpass, GraphHopper and the sqflite cache
│   ├── models/          # API parsing
│   └── repositories/    # Implementations
└── presentation/
    ├── bloc/            # MapBloc and AppSettingsBloc
    ├── pages/           # Splash and map
    └── widgets/, theme/, config/, utils/
```

## Dependency Flow

```
MapPage ──> MapBloc ──> AmenityRepository ──> OverpassAmenityDataSource
   │                                     └──> SqfliteOfflinePoiDataSource
   ├──────> RoutingRepository ──────────────> GraphHopperRoutingDataSource
   └──────> LocationService

MyApp ────> AppSettingsBloc ──> SharedPreferences
```

## How Places Load

1. When the map settles, `MapPage` asks `MapBloc` for the visible bounds. It
   does not ask when zoomed out too far.
2. `MapBloc` runs one request at a time. If the map moves meanwhile, only the
   latest view is loaded next.
3. `AmenityRepositoryImpl` uses the cache when one download from the last 7 days
   covers the whole view. Otherwise it downloads a slightly larger area and
   replaces what was cached there.
4. If the download fails, older cached places are shown when there are any.

## Key Principles Applied

1. **Dependency Inversion** - High-level modules depend on abstractions, not concrete implementations
2. **Single Responsibility** - Each class has one reason to change
3. **Open/Closed Principle** - Open for extension, closed for modification
4. **Interface Segregation** - Specific interfaces over general ones
5. **Separation of Concerns** - Clear layer boundaries

## Testing Benefits

Each layer can be tested independently:
- **Domain**: No external dependencies, pure business logic
- **Data**: Mock HTTP calls, test parsing logic
- **Presentation**: Mock repository, test UI state changes
