import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

class UserLocationState {
  const UserLocationState({
    this.lat,
    this.lng,
    this.isLoading = false,
    this.permissionDenied = false,
    this.serviceDisabled = false,
  });

  final double? lat;
  final double? lng;
  final bool isLoading;
  final bool permissionDenied;
  final bool serviceDisabled;

  bool get hasLocation => lat != null && lng != null;

  UserLocationState copyWith({
    double? lat,
    double? lng,
    bool? isLoading,
    bool? permissionDenied,
    bool? serviceDisabled,
  }) {
    return UserLocationState(
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      isLoading: isLoading ?? this.isLoading,
      permissionDenied: permissionDenied ?? this.permissionDenied,
      serviceDisabled: serviceDisabled ?? this.serviceDisabled,
    );
  }
}

class LocationNotifier extends StateNotifier<UserLocationState> {
  LocationNotifier() : super(const UserLocationState()) {
    refreshIfPermitted();
  }

  /// Checks existing permission without prompting, and fetches location if granted.
  Future<void> refreshIfPermitted() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        state = state.copyWith(serviceDisabled: true, isLoading: false);
        return;
      }
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse) {
        await _fetchPosition();
      }
    } catch (_) {
      // Safe no-op on platforms/tests without location plugin.
    }
  }

  /// Requests location permission from the user and fetches current coordinates.
  Future<void> requestLocation() async {
    state = state.copyWith(isLoading: true);
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        state = const UserLocationState(serviceDisabled: true);
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        state = const UserLocationState(permissionDenied: true);
        return;
      }
      await _fetchPosition();
    } catch (_) {
      state = const UserLocationState(permissionDenied: true);
    }
  }

  Future<void> _fetchPosition() async {
    state = state.copyWith(isLoading: true);
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 8),
      ),
    );
    state = UserLocationState(
      lat: pos.latitude,
      lng: pos.longitude,
      isLoading: false,
    );
  }
}

final locationProvider =
    StateNotifierProvider<LocationNotifier, UserLocationState>(
      (ref) => LocationNotifier(),
    );
