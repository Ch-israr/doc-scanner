abstract final class Routes {
  static const home = '/';
  static const scanner = '/scanner';
  static const settings = '/settings';
  static const reviewPattern = '/review';

  static String review(String imagePath) => Uri(
    path: reviewPattern,
    queryParameters: {'image': imagePath},
  ).toString();
}
