import 'package:connectivity_plus/connectivity_plus.dart';

/// Recognizes the two user-requested Internet transports.
/// Connectivity is a transport hint, not proof that the Internet is reachable.
class NetworkAccess {
  const NetworkAccess._();

  static Future<List<ConnectivityResult>> current() =>
      Connectivity().checkConnectivity();

  static bool hasInternetTransport(List<ConnectivityResult> transports) =>
      transports.contains(ConnectivityResult.wifi) ||
      transports.contains(ConnectivityResult.mobile);

  static bool hasMobileData(List<ConnectivityResult> transports) =>
      transports.contains(ConnectivityResult.mobile);

  static bool hasWifi(List<ConnectivityResult> transports) =>
      transports.contains(ConnectivityResult.wifi);

  static Future<bool> isAvailable() async =>
      hasInternetTransport(await current());
}
