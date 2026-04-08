# Clean Architecture Structure

## File Organization

### Domain Layer (Business Logic)
```
lib/domain/
├── entities/
│   └── amenity_marker.dart          # Core business entity
└── repositories/
    └── amenity_repository.dart      # Interface/contract
```

### Data Layer (Implementation)
```
lib/data/
├── datasources/
│   └── amenity_datasource.dart      # API client (abstract + concrete)
├── models/
│   └── amenity_model.dart          # API model with parsing
└── repositories/
    └── amenity_repository_impl.dart # Repository implementation
```

### Presentation Layer (UI)
```
lib/presentation/
├── pages/
│   └── map_page.dart               # Main map screen
├── widgets/
│   ├── filter_dialog.dart
│   ├── layers_dialog.dart
│   ├── amenity_marker_widget.dart
│   └── map_control_buttons.dart
├── state/
│   └── map_state_manager.dart      # State container
├── theme/
│   └── app_theme.dart              # Theme definitions
├── config/
│   └── responsive_config.dart      # Responsive setup
└── utils/
    ├── extensions.dart             # BuildContext helpers
    └── amenity_utils.dart          # Amenity utilities
```

### Core/Services Layer
```
lib/core/
├── constants/
│   └── map_constants.dart          # App constants
└── services/
    ├── service_locator.dart        # Dependency injection
    └── location_service.dart       # Location abstraction
```

### Entry Point
```
lib/
└── main.dart                       # App initialization
```

## Dependency Flow

```
main.dart
    │
    └─> MyApp (Theme & Responsive setup)
            │
            └─> MapPage (Presentation Layer)
                    │
                    ├─> MapStateManager (State)
                    │       └─> AmenityRepository (Domain)
                    │               └─> AmenityRepositoryImpl (Data)
                    │                   └─> OverpassAmenityDataSource
                    │
                    └─> Widgets (UI Components)
                            └─> Extensions & Utils
```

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
