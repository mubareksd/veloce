import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:veloce/data/datasources/amenity_datasource.dart';
import 'package:veloce/data/repositories/amenity_repository_impl.dart';
import 'package:veloce/domain/repositories/amenity_repository.dart';
import 'package:veloce/presentation/bloc/app_settings_bloc.dart';
import 'package:veloce/presentation/bloc/map_bloc.dart';

final GetIt getIt = GetIt.instance;

void setupServiceLocator() {
  getIt.registerLazySingleton<Dio>(() => Dio());
  getIt.registerLazySingleton<AmenityDataSource>(
    () => OverpassAmenityDataSource(dio: getIt<Dio>()),
  );
  getIt.registerLazySingleton<AmenityRepository>(
    () => AmenityRepositoryImpl(dataSource: getIt<AmenityDataSource>()),
  );
  getIt.registerFactory<MapBloc>(
    () => MapBloc(amenityRepository: getIt<AmenityRepository>()),
  );
  getIt.registerFactory<AppSettingsBloc>(AppSettingsBloc.new);
}
