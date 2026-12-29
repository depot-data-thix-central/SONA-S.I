// Spécification graphique Design Studio — parsing tolérant du JSON IA.
import 'package:flutter/material.dart';

Color _hex(dynamic v, Color fb) {
  final s = (v?.toString() ?? '').replaceAll('#', '').trim();
  final h = int.tryParse(s, radix: 16);
  return (s.length == 6 && h != null) ? Color(0xFF000000 | h) : fb;
}

List<String> _strs(dynamic v) =>
    v is List ? v.map((e) => e.toString()).where((e) => e.isNotEmpty).toList() : const [];

String _str(dynamic v, [String fb = '']) => v?.toString() ?? fb;

class StudioPalette {
  const StudioPalette(this.bg1, this.bg2, this.accent, this.ink, this.banner);
  final Color bg1, bg2, accent, ink, banner;
  factory StudioPalette.fromJson(dynamic raw) {
    final m = raw is Map ? raw : const {};
    return StudioPalette(
      _hex(m['bg1'], const Color(0xFF1B0B3B)),
      _hex(m['bg2'], const Color(0xFF4C1D95)),
      _hex(m['accent'], const Color(0xFFF5C04A)),
      _hex(m['ink'], Colors.white),
      _hex(m['banner'], const Color(0xFFD01F2E)),
    );
  }
}

class StudioBrand {
  const StudioBrand(this.name, this.tagline, this.initial, this.palette);
  final String name, tagline, initial;
  final StudioPalette palette;
  factory StudioBrand.fromJson(dynamic raw) {
    final m = raw is Map ? raw : const {};
    final name = _str(m['name'], 'SONA');
    return StudioBrand(name, _str(m['tagline']),
        _str(m['initial'], name.isNotEmpty ? name[0].toUpperCase() : 'S'),
        StudioPalette.fromJson(m['palette']));
  }
}

class StudioStat {
  const StudioStat(this.value, this.label);
  final String value, label;
}

class StudioSlide {
  const StudioSlide({
    this.layout = 'cover', this.kicker = '', this.title = '', this.highlight = '',
    this.subtitle = '', this.bullets = const [], this.stats = const [],
    this.quote = '', this.author = '', this.cta = '', this.bg = false,
  });
  final String layout, kicker, title, highlight, subtitle, quote, author, cta;
  final List<String> bullets;
  final List<StudioStat> stats;
  final bool bg;
  factory StudioSlide.fromJson(Map m) => StudioSlide(
        layout: _str(m['layout'], 'cover'),
        kicker: _str(m['kicker']), title: _str(m['title']),
        highlight: _str(m['highlight']), subtitle: _str(m['subtitle']),
        bullets: _strs(m['bullets']),
        stats: (m['stats'] is List ? m['stats'] as List : const [])
            .whereType<Map>()
            .map((s) => StudioStat(_str(s['value']), _str(s['label'])))
            .toList(),
        quote: _str(m['quote']), author: _str(m['author']),
        cta: _str(m['cta']), bg: m['bg'] == true,
      );
}

class StudioPanel {
  const StudioPanel(this.role, this.title, this.body, this.bullets);
  final String role, title, body;
  final List<String> bullets;
  factory StudioPanel.fromJson(Map m) => StudioPanel(
      _str(m['role']), _str(m['title']), _str(m['body']), _strs(m['bullets']));
}

class StudioPoster {
  const StudioPoster(this.amount, this.headline, this.sub, this.liveLabel,
      this.theme, this.when, this.where, this.host, this.handle);
  final String amount, headline, sub, liveLabel, when, where, host, handle;
  final List<String> theme;
  factory StudioPoster.fromJson(Map m) => StudioPoster(
      _str(m['amount']), _str(m['headline']), _str(m['sub']),
      _str(m['live_label'], 'LIVE'), _strs(m['theme']), _str(m['when']),
      _str(m['where']), _str(m['host']), _str(m['handle']));
}

class StudioAsset {
  const StudioAsset(this.kind, this.url);
  final String kind, url;
}

class StudioSpec {
  const StudioSpec({
    required this.kind, required this.format, required this.brand,
    this.slides = const [], this.panels = const [], this.poster,
    this.caption = '', this.hashtags = const [], this.assets = const [],
    this.ctaUrl = 'www.sona.com',
  });
  final String kind, format, caption, ctaUrl;
  final StudioBrand brand;
  final List<StudioSlide> slides;
  final List<StudioPanel> panels;
  final StudioPoster? poster;
  final List<String> hashtags;
  final List<StudioAsset> assets;

  Size get logicalSize => switch (format) {
        'post' => const Size(360, 450),
        'square' => const Size(360, 360),
        _ => const Size(360, 640), // story 9:16
      };

  String? get logoUrl =>
      assets.where((a) => a.kind == 'logo').firstOrNull?.url;
  String? bgUrl(int i) =>
      assets.where((a) => a.kind == 'bg_$i').firstOrNull?.url;

  static StudioSpec? tryFrom(Map<String, dynamic>? result) {
    final raw = result?['spec'];
    if (raw is! Map) return null;
    final opts = result?['options'] is Map ? result!['options'] as Map : const {};
    return StudioSpec(
      kind: _str(result?['kind'], 'business_profile'),
      format: _str(opts['format'], 'story'),
      brand: StudioBrand.fromJson(raw['brand']),
      slides: (raw['slides'] is List ? raw['slides'] as List : const [])
          .whereType<Map>().map(StudioSlide.fromJson).toList(),
      panels: (raw['panels'] is List ? raw['panels'] as List : const [])
          .whereType<Map>().map(StudioPanel.fromJson).toList(),
      poster: raw['poster'] is Map ? StudioPoster.fromJson(raw['poster']) : null,
      caption: _str((raw['captions'] is Map ? raw['captions'] : const {})['text']),
      hashtags: _strs((raw['captions'] is Map ? raw['captions'] : const {})['hashtags']),
      assets: (result?['assets'] is List ? result!['assets'] as List : const [])
          .whereType<Map>()
          .map((a) => StudioAsset(_str(a['kind']), _str(a['url'])))
          .toList(),
      ctaUrl: _str(opts['cta_url'], 'www.sona.com'),
    );
  }

  /// Markdown lisible → copier / mémoire / PDF texte existants restent utiles.
  String toMarkdown() {
    final b = StringBuffer('# ${brand.name}\n${brand.tagline}\n');
    for (final s in slides) {
      b.writeln('\n## ${s.title}${s.highlight.isNotEmpty ? ' ${s.highlight}' : ''}');
      if (s.subtitle.isNotEmpty) b.writeln(s.subtitle);
      if (s.quote.isNotEmpty) b.writeln('> ${s.quote} — ${s.author}');
      for (final x in s.bullets) { b.writeln('- $x'); }
      for (final x in s.stats) { b.writeln('- **${x.value}** · ${x.label}'); }
    }
    for (final p in panels) {
      b.writeln('\n## [${p.role}] ${p.title}\n${p.body}');
      for (final x in p.bullets) { b.writeln('- $x'); }
    }
    if (poster != null) {
      b.writeln('\n## ${poster!.headline}\n${poster!.amount} ${poster!.sub}');
      b.writeln('${poster!.liveLabel} · ${poster!.when} · ${poster!.where}');
      for (final t in poster!.theme) { b.writeln('- $t'); }
      b.writeln('${poster!.host} ${poster!.handle}');
    }
    if (caption.isNotEmpty) b.writeln('\n## Caption social\n$caption');
    if (hashtags.isNotEmpty) b.writeln(hashtags.map((h) => '#$h').join(' '));
    return b.toString();
  }
}
