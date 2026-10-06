import 'package:cloudy_xui/cloudy_xui_method_channel.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

/// The platform interface implemented by each host platform.
abstract class CloudyXuiPlatform extends PlatformInterface {
  /// Constructs a CloudyXuiPlatform.
  new() : super(token: _token);

  static final Object _token = Object();

  static CloudyXuiPlatform _instance = MethodChannelCloudyXui();

  /// The default instance of [CloudyXuiPlatform] to use.
  ///
  /// Defaults to [MethodChannelCloudyXui].
  static CloudyXuiPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [CloudyXuiPlatform] when
  /// they register themselves.
  static set instance(CloudyXuiPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  /// Returns the host platform's OS version.
  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
