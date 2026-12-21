/// What a CI server says of its own network (`GET /api/v1/status`): the
/// address of the page it serves there ([landingUrl], perhaps by a `.local`
/// name) and its own address on that network ([lanAddress], an IP); either
/// null when it does not say.
typedef CiServerNetwork = ({String? landingUrl, String? lanAddress});
