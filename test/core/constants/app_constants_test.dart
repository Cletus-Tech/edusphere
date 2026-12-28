import 'package:flutter_test/flutter_test.dart';
import 'package:lenora/core/constants/app_constants.dart';

void main() {
  group('Lenora product identity', () {
    test('uses the approved product name and tagline', () {
      expect(AppConstants.appName, 'Lenora');
      expect(AppConstants.appTagline, 'Learn. Grow. Achieve.');
      expect(AppConstants.ownerBrand, 'Cletus Tech');
    });
  });
}
