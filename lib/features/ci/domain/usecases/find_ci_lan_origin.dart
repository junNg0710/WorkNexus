import '../value_objects/ci_server_network.dart';

/// Where a phone on the CI server's network reaches it, as the server's own
/// web page has phones do: its page's address, with a `.local` name (which
/// a phone often cannot look up) swapped for the server's IP; another name
/// is left as it is. Null, so the server's own address is used, when the
/// server gives no page or no IP.
class FindCiLanOrigin {
  const FindCiLanOrigin();

  String? call(CiServerNetwork network) {
    final (:landingUrl, :lanAddress) = network;
    if (landingUrl == null || lanAddress == null) return null;
    final page = Uri.tryParse(landingUrl);
    if (page == null || page.host.isEmpty) return null;
    if (page.scheme != 'http' && page.scheme != 'https') return null;
    final local = page.host.toLowerCase().endsWith('.local');
    return (local ? page.replace(host: lanAddress) : page).origin;
  }
}
