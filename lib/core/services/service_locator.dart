import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:veloce/data/datasources/amenity_datasource.dart';
import 'package:veloce/data/datasources/graphhopper_routing_datasource.dart';
import 'package:veloce/data/datasources/offline_poi_datasource.dart';
import 'package:veloce/data/repositories/amenity_repository_impl.dart';
import 'package:veloce/data/repositories/routing_repository_impl.dart';
import 'package:veloce/domain/repositories/amenity_repository.dart';
import 'package:veloce/domain/repositories/routing_repository.dart';
import 'package:veloce/presentation/bloc/app_settings_bloc.dart';
import 'package:veloce/presentation/bloc/map_bloc.dart';

final GetIt getIt = GetIt.instance;

void setupServiceLocator() {
  const graphHopperApiKey = String.fromEnvironment('GRAPHHOPPER_API_KEY');

  getIt
    ..registerLazySingleton<Dio>(
      () => Dio(BaseOptions(connectTimeout: const Duration(seconds: 10))),
    )
    ..registerLazySingleton<AmenityDataSource>(
      () => OverpassAmenityDataSource(dio: getIt<Dio>()),
    )
    ..registerLazySingleton<OfflinePoiDataSource>(
      SqfliteOfflinePoiDataSource.new,
    )
    ..registerLazySingleton<AmenityRepository>(
      () => AmenityRepositoryImpl(
        dataSource: getIt<AmenityDataSource>(),
        offlineDataSource: getIt<OfflinePoiDataSource>(),
      ),
    )
    ..registerLazySingleton<RoutingDataSource>(
      () => GraphHopperRoutingDataSource(
        dio: getIt<Dio>(),
        apiKey: graphHopperApiKey,
      ),
    )
    ..registerLazySingleton<RoutingRepository>(
      () => RoutingRepositoryImpl(dataSource: getIt<RoutingDataSource>()),
    )
    ..registerFactory<MapBloc>(
      () => MapBloc(amenityRepository: getIt<AmenityRepository>()),
    )
    ..registerFactory<AppSettingsBloc>(AppSettingsBloc.new);
}
