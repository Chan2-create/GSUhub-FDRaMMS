import 'external_link_stub.dart'
    if (dart.library.js_interop) 'external_link_web.dart'
    as platform;

/// Opens an external HTTP(S) [url] in a new browser tab when running on web.
///
/// Returns `true` when the platform handled opening the URL directly.
bool openExternalUrl(String url) => platform.openExternalUrl(url);
