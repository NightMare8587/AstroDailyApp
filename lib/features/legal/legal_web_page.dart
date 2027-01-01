import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/config.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';

/// Builds the page that shows a web address inside the app. Tests replace it, because a real web view needs a phone.
final legalPageBuilderProvider = Provider<Widget Function(String title, String url)>(
  (ref) => (title, url) => LegalWebPage(title: title, url: url),
);

/// May the web view go to [url]? Only to our own site ([origin] is its scheme, host and port), or the blank page.
/// Anything else (another site, mailto:, tel:, an app link) is refused. Written so that odd addresses never throw:
/// `Uri.origin` throws for schemes other than http and https.
bool allowNavigation(String url, String origin) {
  if (url == 'about:blank') return true;
  final uri = Uri.tryParse(url);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return false;
  return uri.origin == origin;
}

/// A page from our own site (Terms, Privacy) shown inside the app, with a back arrow and a retry if it cannot load.
class LegalWebPage extends ConsumerStatefulWidget {
  const LegalWebPage({super.key, required this.title, required this.url});
  final String title;
  final String url;
  @override
  ConsumerState<LegalWebPage> createState() => _LegalWebPageState();
}

class _LegalWebPageState extends ConsumerState<LegalWebPage> {
  late final WebViewController _web;
  int _progress = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    final origin = Uri.parse(widget.url).origin;
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.disabled) // these pages are plain text: no scripts needed
      ..setBackgroundColor(Night.night950)
      ..setNavigationDelegate(NavigationDelegate(
        // Stay on our own site: anything else would turn this into a general browser.
        onNavigationRequest: (r) => allowNavigation(r.url, origin) ? NavigationDecision.navigate : NavigationDecision.prevent,
        onPageStarted: (_) => setState(() {
          _failed = false;
          _progress = 0;
        }),
        onProgress: (p) => setState(() => _progress = p),
        onPageFinished: (_) => setState(() => _progress = 100),
        // A 404 or 500 from our server would otherwise show raw JSON; show the retry message instead. Only for the page
        // itself: the web view also asks for /favicon.ico, which the server does not have, and that must not count.
        onHttpError: (e) {
          final code = e.response?.statusCode;
          final path = Uri.parse(widget.url).path;
          if (code != null && code >= 400 && e.request?.uri.path == path) setState(() => _failed = true);
        },
        onWebResourceError: (e) {
          if (e.isForMainFrame ?? true) setState(() => _failed = true);
        },
      ))
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(
        backgroundColor: Night.night950,
        elevation: 0,
        title: Text(widget.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        bottom: _progress < 100 && !_failed
            ? PreferredSize(preferredSize: const Size.fromHeight(2), child: LinearProgressIndicator(value: _progress / 100, minHeight: 2, color: Night.violet, backgroundColor: Colors.transparent))
            : null,
      ),
      body: _failed
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(s.pageLoadFailed, key: const ValueKey('legal-failed'), textAlign: TextAlign.center, style: const TextStyle(color: Night.muted, height: 1.5)),
                  const SizedBox(height: 14),
                  OutlinedButton(
                    key: const ValueKey('legal-retry'),
                    onPressed: () {
                      setState(() => _failed = false);
                      _web.loadRequest(Uri.parse(widget.url));
                    },
                    child: Text(s.retry),
                  ),
                ]),
              ),
            )
          : WebViewWidget(controller: _web),
    );
  }
}

/// "By continuing you agree to our Terms and Conditions and Privacy Policy." with both names tappable.
class LegalNote extends ConsumerStatefulWidget {
  const LegalNote({super.key});
  @override
  ConsumerState<LegalNote> createState() => _LegalNoteState();
}

class _LegalNoteState extends ConsumerState<LegalNote> {
  late final TapGestureRecognizer _terms = TapGestureRecognizer()..onTap = () => _open(true);
  late final TapGestureRecognizer _privacy = TapGestureRecognizer()..onTap = () => _open(false);

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  void _open(bool terms) {
    final s = ref.read(settingsProvider).s;
    final build = ref.read(legalPageBuilderProvider);
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => terms ? build(s.legalTerms, AppConfig.termsUrl) : build(s.legalPrivacy, AppConfig.privacyUrl),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    const base = TextStyle(fontSize: 11, height: 1.6, color: Color(0xFF6F6C99));
    const link = TextStyle(fontSize: 11, height: 1.6, color: Color(0xFFB9ADFF), fontWeight: FontWeight.w600, decoration: TextDecoration.underline, decorationColor: Color(0x80B9ADFF));
    return Text.rich(
      key: const ValueKey('legal-note'),
      TextSpan(style: base, children: [
        TextSpan(text: s.legalLead),
        TextSpan(text: s.legalTerms, style: link, recognizer: _terms),
        TextSpan(text: s.legalAnd),
        TextSpan(text: s.legalPrivacy, style: link, recognizer: _privacy),
        TextSpan(text: s.legalTail),
      ]),
      textAlign: TextAlign.center,
    );
  }
}

/// What Meta is told, said beside the setup page's button, with the Privacy Policy tappable.
class MetaNote extends ConsumerStatefulWidget {
  const MetaNote({super.key});
  @override
  ConsumerState<MetaNote> createState() => _MetaNoteState();
}

class _MetaNoteState extends ConsumerState<MetaNote> {
  late final TapGestureRecognizer _privacy = TapGestureRecognizer()..onTap = _open;

  @override
  void dispose() {
    _privacy.dispose();
    super.dispose();
  }

  void _open() {
    final s = ref.read(settingsProvider).s;
    final build = ref.read(legalPageBuilderProvider);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => build(s.legalPrivacy, AppConfig.privacyUrl)));
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    const base = TextStyle(fontSize: 12, height: 1.5, color: Night.muted);
    const link = TextStyle(color: Color(0xFFB9ADFF), fontWeight: FontWeight.w600, decoration: TextDecoration.underline, decorationColor: Color(0x80B9ADFF));
    return SizedBox(
      width: double.infinity,
      child: Text.rich(
        key: const ValueKey('meta-note'),
        TextSpan(style: base, children: [
          TextSpan(text: s.metaNote),
          TextSpan(text: s.legalPrivacy, style: link, recognizer: _privacy),
        ]),
        textAlign: TextAlign.center,
      ),
    );
  }
}
