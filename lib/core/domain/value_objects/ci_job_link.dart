/// A link to a job on a CI server, as its web app writes one:
/// `https://ci.example.com/#/jobs/<id>`, perhaps with a page of the job after
/// the id (`/artifacts`). [host] is lower case, without the port; [origin] is
/// where the link points (scheme, host and port), for opening its pages.
typedef CiJobLink = ({String host, String origin, String id});

/// A job id: letters, digits, `-` and `_`, as the server makes them
/// (`j-hp6t9vysdg-183`); anything else is not a job.
final _id = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]{0,79}$');

/// The web app's own pages under `#/jobs/`, which are no job.
const _pages = {'actions', 'new'};

/// The job [url] links to, or null when it is no such link.
CiJobLink? parseCiJobLink(String url) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null || uri.host.isEmpty) return null;
  if (uri.scheme != 'https' && uri.scheme != 'http') return null;
  final route = uri.fragment.split('?').first.split('/');
  // "/jobs/<id>[/…]" splits to ["", "jobs", id, …].
  if (route.length < 3 || route[0].isNotEmpty || route[1] != 'jobs') {
    return null;
  }
  final id = route[2];
  if (!_id.hasMatch(id) || _pages.contains(id)) return null;
  return (host: uri.host.toLowerCase(), origin: uri.origin, id: id);
}

/// The address of [link]'s job in the web app: its main page, or [page] of
/// it (`artifacts`).
String ciJobWebUrl(CiJobLink link, {String? page}) =>
    '${link.origin}/#/jobs/${link.id}${page == null ? '' : '/$page'}';

/// A [file] [link]'s job built, as the CI server serves it:
/// `<server>/<job id>/<file>`, which a phone on its network can fetch.
String ciJobFileUrl(CiJobLink link, String file) =>
    '${link.origin}/${Uri.encodeComponent(link.id)}/'
    '${Uri.encodeComponent(file)}';
