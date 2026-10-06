import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/cloudy_xui_method_channel.dart';
import 'package:cloudy_xui/cloudy_xui_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockCloudyXuiPlatform
    with MockPlatformInterfaceMixin
    implements CloudyXuiPlatform {
  @override
  Future<String?> getPlatformVersion() => Future.value('42');
}

void main() {
  final initialPlatform = CloudyXuiPlatform.instance;

  test('$MethodChannelCloudyXui is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelCloudyXui>());
  });

  test('getPlatformVersion', () async {
    final cloudyXuiPlugin = CloudyXui();
    final fakePlatform = MockCloudyXuiPlatform();
    CloudyXuiPlatform.instance = fakePlatform;

    expect(await cloudyXuiPlugin.getPlatformVersion(), '42');
  });
}
