import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/chat.dart';
import '../../core/api/planet_cards.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/providers.dart';
import '../../core/theme/planet_icon.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../ask/ask_screen.dart';
import '../premium/paywall_page.dart';

/// Hands a card's picture to the phone's share sheet. Tests replace this.
Future<void> Function(Uint8List png, String name) planetCardSharer =
    _shareToSystem;

Future<void> _shareToSystem(Uint8List png, String name) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$name');
  await file.writeAsBytes(png, flush: true);
  await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path, mimeType: 'image/png')]),
  );
}

/// The day's five planet cards as swipeable full-screen story cards: one life area each, with the planet that stands
/// for it, where it sits in the person's chart, and the day's lines.
class PlanetStoryPage extends ConsumerStatefulWidget {
  const PlanetStoryPage({super.key, this.initialArea});
  final String? initialArea;

  @override
  ConsumerState<PlanetStoryPage> createState() => _PlanetStoryPageState();
}

class _PlanetStoryPageState extends ConsumerState<PlanetStoryPage> {
  final _controller = PageController();
  final _shareKey = GlobalKey();
  int _page = 0;
  bool _sharing =
      false; // while the picture is taken, the card carries the app name

  /// Takes a picture of the card on screen (with the app name on it) and opens the share sheet.
  Future<void> _share(PlanetCard card) async {
    if (_sharing) return;
    final ratio = MediaQuery.of(context).devicePixelRatio;
    setState(() => _sharing = true);
    await WidgetsBinding.instance.endOfFrame;
    Uint8List? png;
    try {
      final boundary =
          _shareKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      final image = await boundary?.toImage(pixelRatio: ratio);
      png = (await image?.toByteData(
        format: ui.ImageByteFormat.png,
      ))?.buffer.asUint8List();
    } catch (_) {
      png =
          null; // nothing to show: the card is still on screen and can be shared again
    }
    // The app name is only for the picture: take it off again before the share sheet opens.
    if (mounted) setState(() => _sharing = false);
    if (png == null) return;
    try {
      await planetCardSharer(png, 'astrodaily-${card.area}.png');
    } catch (_) {}
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final cards = ref.watch(planetCardsProvider);
    return Scaffold(
      backgroundColor: const Color(0xFF07050C),
      body: StarryBackground(child: SafeArea(
        child: cards.when(
          loading: () => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(
                  key: ValueKey('planets-loading'),
                ),
                const SizedBox(height: 16),
                Text(
                  s.planetsWriting,
                  style: const TextStyle(color: Night.muted),
                ),
              ],
            ),
          ),
          error: (_, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  s.planetsFailed,
                  key: const ValueKey('planets-failed'),
                  style: const TextStyle(color: Night.muted),
                ),
                const SizedBox(height: 12),
                TextButton(
                  key: const ValueKey('planets-retry'),
                  onPressed: () => ref.invalidate(planetCardsProvider),
                  child: Text(s.tryAgain),
                ),
              ],
            ),
          ),
          data: (all) {
            // The cards a free account can read come first; the locked ones follow in their usual order.
            final list = [
              ...all.where((c) => !c.locked),
              ...all.where((c) => c.locked),
            ];
            return Stack(
              children: [
                PageView.builder(
                  key: const ValueKey('planet-pages'),
                  controller: _controller,
                  itemCount: list.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) => i == _page
                      ? RepaintBoundary(
                          key: _shareKey,
                          child: PlanetStoryCard(
                            card: list[i],
                            lang: settings.lang,
                            s: s,
                            watermark: _sharing,
                            bottomGap: _sharing ? 0 : 56,
                          ),
                        )
                      : PlanetStoryCard(
                          card: list[i],
                          lang: settings.lang,
                          s: s,
                          bottomGap: 56,
                        ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  top: 8,
                  child: Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            for (var i = 0; i < list.length; i++)
                              Expanded(
                                child: Container(
                                  key: ValueKey('planet-dot-$i'),
                                  height: 3,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(2),
                                    color: i <= _page
                                        ? Colors.white
                                        : const Color(0x33FFFFFF),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (!list[_page].locked)
                        IconButton(
                          key: const ValueKey('planet-share'),
                          tooltip: s.shareCard,
                          onPressed: () => _share(list[_page]),
                          icon: const Icon(
                            Icons.share_rounded,
                            color: Night.muted,
                          ),
                        ),
                      IconButton(
                        key: const ValueKey('planets-close'),
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Night.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!list[_page].locked)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 18,
                    child: Center(
                      child: AskAboutButton(topic: _topic(list[_page], s)),
                    ),
                  ),
              ],
            );
          },
        ),
      )),
    );
  }
}

/// What the guide is told about a planet card: the planet and area, where it sits, and the card's own text.
AskTopic _topic(PlanetCard c, Strings s) => AskTopic(
  source: 'planet',
  label: '${c.planetName.of(s.lang)}, ${c.areaName.of(s.lang)}',
  note: '${c.headline}. ${c.message}',
  starters: s.askStarters('planet'),
);

/// One planet card.
class PlanetStoryCard extends StatelessWidget {
  const PlanetStoryCard({
    super.key,
    required this.card,
    required this.lang,
    required this.s,
    this.watermark = false,
    this.bottomGap = 0,
  });
  final double
  bottomGap; // room left under the text for a button laid over the card
  final bool watermark; // the app name at the bottom, for the shared picture
  final PlanetCard card;
  final String lang;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final color = Night.areaColor(card.area);
    final area = lang == 'hi'
        ? card.areaName.of(lang)
        : card.areaName.of(lang).toUpperCase();
    final planet = lang == 'hi'
        ? card.planetName.of(lang)
        : card.planetName.of(lang).toUpperCase();
    final line = (card.inHouse ?? card.inSign)?.of(lang);
    return Container(
      key: ValueKey('planet-card-${card.area}'),
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.35),
          radius: 0.9,
          // The shared picture has no sky behind it, so it keeps its own dark edge.
          colors: [color.withValues(alpha: 0.30), watermark ? const Color(0xFF07050C) : color.withValues(alpha: 0)],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(28, 40, 28, 24 + bottomGap),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: box.maxHeight - 64 - bottomGap,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  area,
                  key: const ValueKey('planet-area'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3,
                    color: color,
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.35),
                        blurRadius: 60,
                        spreadRadius: 6,
                      ),
                    ],
                  ),
                  child: PlanetIcon(card.planet, size: 168),
                ),
                const SizedBox(height: 28),
                if (card.locked)
                  const Icon(
                    Icons.lock_rounded,
                    key: ValueKey('planet-lock'),
                    size: 34,
                    color: Night.gold,
                  )
                else
                  Text(
                    card.headline,
                    key: const ValueKey('planet-headline'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'serif',
                      fontSize: 30,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                const SizedBox(height: 20),
                Text(
                  s.planetYour.replaceAll('{p}', planet),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2.5,
                    color: Color(0xFFE9B7A6),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  s.planetPlaced
                      .replaceAll('{s}', card.sign.name.of(lang))
                      .replaceAll(
                        '{h}',
                        s.houseN.replaceAll('{n}', '${card.house}'),
                      ),
                  key: const ValueKey('planet-placed'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'serif',
                    fontStyle: FontStyle.italic,
                    fontSize: 19,
                  ),
                ),
                if (line != null && !card.locked) ...[
                  const SizedBox(height: 12),
                  Text(
                    line,
                    key: const ValueKey('planet-meaning'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'serif',
                      fontStyle: FontStyle.italic,
                      fontSize: 15,
                      height: 1.5,
                      color: Night.muted,
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                if (card.locked)
                  OutlinedButton(
                    key: const ValueKey('planet-unlock'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Night.gold,
                      side: const BorderSide(color: Night.gold),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 12,
                      ),
                    ),
                    onPressed: () => PaywallPage.openLocked(context, 'planet_story'),
                    child: Text(
                      s.unlockPremium,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  )
                else
                  Container(
                    key: const ValueKey('planet-message'),
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: color.withValues(alpha: 0.35)),
                    ),
                    child: Column(
                      children: [
                        Text(
                          card.message,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 14.5, height: 1.5),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          s.planetScore.replaceAll('{n}', '${card.score}'),
                          key: const ValueKey('planet-score'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (watermark) ...[
                  const SizedBox(height: 26),
                  const Text(
                    'ASTRODAILY',
                    key: ValueKey('planet-watermark'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 4,
                      color: Night.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
