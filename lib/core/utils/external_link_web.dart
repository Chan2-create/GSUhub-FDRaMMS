import 'package:web/web.dart' as web;

/// Opens [url] in a new browser tab with `noopener,noreferrer`.
bool openExternalUrl(String url) {
  web.window.open(url, '_blank', 'noopener,noreferrer');
  return true;
}
