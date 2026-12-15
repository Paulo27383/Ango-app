import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/core/network/network_access.dart';

void main() {
  test('accepts Wi-Fi transport', () {
    expect(
      NetworkAccess.hasInternetTransport([ConnectivityResult.wifi]),
      isTrue,
    );
  });

  test('accepts mobile-data transport', () {
    expect(
      NetworkAccess.hasInternetTransport([ConnectivityResult.mobile]),
      isTrue,
    );
  });

  test('rejects no connection', () {
    expect(
      NetworkAccess.hasInternetTransport([ConnectivityResult.none]),
      isFalse,
    );
  });

  test('distinguishes mobile data from Wi-Fi', () {
    expect(
      NetworkAccess.hasMobileData([ConnectivityResult.mobile]),
      isTrue,
    );
    expect(
      NetworkAccess.hasMobileData([ConnectivityResult.wifi]),
      isFalse,
    );
  });
}
