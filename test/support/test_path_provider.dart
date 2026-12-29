import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class TestPathProvider extends PathProviderPlatform {
  final String directory;
  TestPathProvider(this.directory);
  @override
  Future<String?> getApplicationDocumentsPath() async => directory;
}
