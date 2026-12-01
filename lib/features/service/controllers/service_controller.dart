import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/storage/app_preferences.dart';
import '../data/customer_service_remote_data_source.dart';
import '../data/service_data.dart';
import '../data/service_repository.dart';
import '../domain/models/service_model.dart';

class ServiceController extends ChangeNotifier {
  ServiceController({
    ServiceRepository? repository,
    this.preferences,
    List<ServiceModel>? initialServices,
    String? initialFilter,
    CustomerServiceDetailApi? detailApi,
  }) : _detailApi = detailApi,
       _repository = repository,
       _allServices = List<ServiceModel>.from(
         initialServices ?? const <ServiceModel>[],
       ),
       _selectedFilter = filters.contains(initialFilter)
           ? initialFilter!
           : filters.first {
    _subscription = repository?.watchServices().listen((services) {
      if (services.isNotEmpty) _applyServices(services);
    });
    if (repository != null) {
      unawaited(repository.refresh().catchError((_) => false));
    }
  }

  /// Default chips used before the catalogue is loaded.
  static const List<String> filters = ServiceData.filters;

  /// Filter chips built from the services currently loaded from the API, so a
  /// category added in the admin dashboard shows up here automatically.
  List<String> get filterOptions {
    final categories =
        _allServices
            .map((service) => service.category.trim())
            .where((category) => category.isNotEmpty)
            .toSet()
          ..remove(filters.first);
    if (_selectedFilter != filters.first) categories.add(_selectedFilter);
    final sorted = categories.toList()..sort();
    if (categories.isEmpty) return filters;
    return [filters.first, ...sorted];
  }

  final AppPreferences? preferences;
  final CustomerServiceDetailApi? _detailApi;
  final ServiceRepository? _repository;
  final Set<String> _loadedDetails = <String>{};
  late List<ServiceModel> _allServices;
  late String _selectedFilter;
  String _searchQuery = '';
  ServiceModel? _selectedService;
  StreamSubscription<List<ServiceModel>>? _subscription;

  String get selectedFilter => _selectedFilter;
  String get searchQuery => _searchQuery;
  ServiceModel? get selectedService => _selectedService;

  ServiceModel? findServiceById(String? serviceId) {
    if (serviceId == null) {
      return null;
    }

    for (final service in _allServices) {
      if (service.id == serviceId) {
        return service;
      }
    }

    return null;
  }

  ServiceModel? findServiceForHistory(String historyServiceName) {
    final normalizedName = historyServiceName.toLowerCase().trim();
    if (normalizedName.isEmpty) return null;
    for (final service in _allServices) {
      if (service.title.toLowerCase() == normalizedName) return service;
    }
    return null;
  }

  /// Re-reads the catalogue from the backend (new photos, prices, categories)
  /// without restarting the app.
  Future<bool> refreshServices() async {
    try {
      final repo = _repository;
      if (repo == null) return false;
      if (!await repo.refresh()) return false;
      final services = await repo.readServices();
      _loadedDetails.clear();
      _applyServices(services);
      final selectedId = _selectedService?.id;
      if (selectedId != null) await loadServiceDetail(selectedId);
      return true;
    } catch (_) {
      // offline: keep the cached catalogue
      return false;
    }
  }

  /// Every service loaded from the backend (unfiltered).
  List<ServiceModel> get allServices => List.unmodifiable(_allServices);

  List<ServiceModel> get visibleServices {
    final normalizedQuery = _searchQuery.trim().toLowerCase();

    return _allServices
        .where((service) {
          final matchesFilter =
              _selectedFilter == filterOptions.first ||
              service.category.trim() == _selectedFilter;
          final matchesSearch =
              normalizedQuery.isEmpty ||
              service.title.toLowerCase().contains(normalizedQuery) ||
              service.description.toLowerCase().contains(normalizedQuery) ||
              service.category.toLowerCase().contains(normalizedQuery);

          return matchesFilter && matchesSearch;
        })
        .toList(growable: false);
  }

  void selectFilter(String filter) {
    if (!filterOptions.contains(filter) || filter == _selectedFilter) {
      return;
    }

    _selectedFilter = filter;
    notifyListeners();
    unawaited(preferences?.saveLastServiceFilter(filter));
  }

  void updateSearchQuery(String query) {
    if (query == _searchQuery) {
      return;
    }

    _searchQuery = query;
    notifyListeners();
  }

  void openCategory(String? category) {
    resetFilters();
    if (category == null || category.trim().isEmpty) return;
    _selectedFilter = category.trim();
    notifyListeners();
    unawaited(preferences?.saveLastServiceFilter(_selectedFilter));
  }

  void resetFilters() {
    if (_selectedFilter == filterOptions.first && _searchQuery.isEmpty) {
      return;
    }

    _selectedFilter = filterOptions.first;
    _searchQuery = '';
    notifyListeners();
    unawaited(preferences?.removeLastServiceFilter());
  }

  void selectService(ServiceModel service) {
    if (identical(service, _selectedService)) {
      return;
    }

    _selectedService = service;
    notifyListeners();
    unawaited(loadServiceDetail(service.id));
  }

  /// Fetches the facility list for [serviceId] once and enriches the cached
  /// service so the detail page can show `benefits`.
  Future<void> loadServiceDetail(String serviceId) async {
    final api = _detailApi;
    if (api == null || _loadedDetails.contains(serviceId)) return;
    _loadedDetails.add(serviceId);
    try {
      final detailed = await api.fetchDetail(serviceId);
      if (detailed == null || detailed.detail == null) {
        _loadedDetails.remove(serviceId);
        return;
      }
      _allServices = _allServices
          .map((service) => service.id == detailed.id ? detailed : service)
          .toList(growable: false);
      if (_selectedService?.id == detailed.id) _selectedService = detailed;
      notifyListeners();
    } catch (_) {
      _loadedDetails.remove(serviceId);
    }
  }

  void _applyServices(List<ServiceModel> services) {
    final previous = _selectedService;
    _allServices = List<ServiceModel>.from(services);
    final updated = findServiceById(previous?.id);
    // The catalogue response omits inclusions. Keep the current detail visible
    // until the separate detail request succeeds.
    _selectedService =
        updated != null && updated.detail == null && previous?.detail != null
        ? previous
        : updated;
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
