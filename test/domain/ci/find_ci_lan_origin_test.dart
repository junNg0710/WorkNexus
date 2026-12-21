import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/ci/data/mappers/ci_server_network_mapper.dart';
import 'package:work_nexus/features/ci/domain/usecases/find_ci_lan_origin.dart';

void main() {
  const find = FindCiLanOrigin();

  test("a .local page name is swapped for the server's IP, its port kept", () {
    expect(
      find((landingUrl: 'http://ci-box.local:8080/', lanAddress: '10.0.0.5')),
      'http://10.0.0.5:8080',
    );
    expect(
      find((landingUrl: 'https://CI-Box.Local/home', lanAddress: '10.0.0.5')),
      'https://10.0.0.5',
    );
  });

  test('without the IP or the page, nothing: the server address is used', () {
    expect(
      find((landingUrl: 'http://ci-box.local:8080', lanAddress: null)),
      isNull,
    );
    expect(find((landingUrl: null, lanAddress: '10.0.0.5')), isNull);
    expect(find((landingUrl: 'not a page', lanAddress: '10.0.0.5')), isNull);
  });

  test('another name is left as it is', () {
    expect(
      find((landingUrl: 'http://ci.example.com:8080/', lanAddress: '10.0.0.5')),
      'http://ci.example.com:8080',
    );
  });

  test("the server's status gives its page and IP; blanks are none", () {
    expect(
      CiServerNetworkMapper.fromJson({
        'hostname': 'ci-box.local',
        'landing_url': 'http://ci-box.local:8080',
        'lan_address': ' 10.0.0.5 ',
      }),
      (landingUrl: 'http://ci-box.local:8080', lanAddress: '10.0.0.5'),
    );
    expect(
      CiServerNetworkMapper.fromJson({'landing_url': '', 'lan_address': 5}),
      (landingUrl: null, lanAddress: null),
    );
  });
}
