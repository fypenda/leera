import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

// The drawings of the December redesign ("Leera — refonte vivante"):
// the topic worlds, the rewards and the scene of today's challenge, as the
// canvas draws them.

/// One of the redesign's drawings, at [width] by [height].
class Illustration extends StatelessWidget {
  const Illustration(
    this.svg, {
    super.key,
    required this.width,
    required this.height,
    this.semanticLabel,
  });

  final String svg;
  final double width;
  final double height;

  /// Null for a decoration, which VoiceOver skips.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final picture = SvgPicture.string(
      svg,
      width: width,
      height: height,
      excludeFromSemantics: semanticLabel == null,
      semanticsLabel: semanticLabel,
    );
    return picture;
  }
}

/// The eight worlds the topics belong to.
enum TopicWorld {
  nature('Nature', Color(0xFFD6F0E0)),
  science('Science', Color(0xFFFCE3D6)),
  travel('Travel', Color(0xFFDDF3F6)),
  tech('Tech', Color(0xFFE4E7F6)),
  society('Society', Color(0xFFFFF1CC)),
  culture('Culture', Color(0xFFFCE3D6)),
  business('Business', Color(0xFFDDF3F6)),
  history('History', Color(0xFFF3E4D8));

  const TopicWorld(this.label, this.background);

  final String label;
  final Color background;

  /// The world a theme belongs to.
  static TopicWorld of(String theme) => switch (theme) {
    'Environment' => nature,
    'Science' || 'Space' || 'Health' => science,
    'Africa' || 'Geopolitics' => travel,
    'Technology' => tech,
    'Society' || 'Psychology' || 'Philosophy' => society,
    'Arts & culture' || 'Language' || 'Food' || 'Sport' => culture,
    'Business' || 'Economy' => business,
    'History' => history,
    _ => society,
  };

  /// Its icon: a filled shape and a line, on 48 by 48.
  String get svg {
    final (fill, colour, line) = switch (this) {
      nature => (
        'M10 38C8 20 20 8 40 8c0 20-12 32-30 30z',
        '#5DB87F',
        'M10 38L30 18',
      ),
      science => (
        'M14 30h20l4 7a3 3 0 0 1-3 4H13a3 3 0 0 1-3-4z',
        '#F07A4A',
        'M18 6h12M20 6v12l-10 18a3 3 0 0 0 3 5h22a3 3 0 0 0 3-5L28 18V6',
      ),
      travel => (
        'M24 6a18 18 0 1 0 0 36a18 18 0 1 0 0-36z',
        '#5FC4D2',
        'M8 22l26-8-4 6 6 8-4 2-6-6-6 4',
      ),
      tech => (
        'M14 14h20v20H14z',
        '#8E9BE0',
        'M18 6v6M24 6v6M30 6v6M18 36v6M24 36v6M30 36v6M6 18h6M6 24h6M6 30h6M36 18h6M36 24h6M36 30h6',
      ),
      society => (
        'M6 40a10 10 0 0 1 20 0zM22 40a10 10 0 0 1 20 0z',
        '#FFC857',
        'M16 22a5 5 0 1 0 0-10a5 5 0 1 0 0 10zM32 22a5 5 0 1 0 0-10a5 5 0 1 0 0 10z',
      ),
      culture => (
        'M14 34a5 5 0 1 0 0 1zM34 30a5 5 0 1 0 0 1z',
        '#F09669',
        'M19 34V12l20-4v22',
      ),
      business => (
        'M10 26h6v14h-6zM21 18h6v22h-6zM32 10h6v30h-6z',
        '#2A9DAD',
        'M6 42h36',
      ),
      history => (
        'M6 18L24 7l18 11z',
        '#E9B79C',
        'M10 22v14M19 22v14M29 22v14M38 22v14M6 40h36',
      ),
    };
    return '<svg viewBox="0 0 48 48"><path d="$fill" fill="$colour"/>'
        '<path d="$line" fill="none" stroke="#24323A" stroke-width="3" '
        'stroke-linecap="round" stroke-linejoin="round"/></svg>';
  }
}

/// Each theme's own drawing, in the style of the worlds: a filled shape in
/// the theme's colour and an ink line, on 48 by 48, on a soft background.
abstract final class ThemeArt {
  static const _art = <String, (String, String, String, Color)>{
    'Africa': (
      'M3 17c4-6 12-8 21-8s17 2 21 8c-4 3-12 5-21 5S7 20 3 17z',
      '#5DB87F',
      'M24 21v21M24 30l-8-8M24 27l8-6M10 42h28',
      Color(0xFFFFF1CC),
    ),
    'History': (
      'M6 18L24 7l18 11z',
      '#E9B79C',
      'M10 22v14M19 22v14M29 22v14M38 22v14M6 40h36',
      Color(0xFFF3E4D8),
    ),
    'Technology': (
      'M14 14h20v20H14z',
      '#8E9BE0',
      'M18 6v6M24 6v6M30 6v6M18 36v6M24 36v6M30 36v6M6 18h6M6 24h6M6 30h6M36 18h6M36 24h6M36 30h6',
      Color(0xFFE4E7F6),
    ),
    'Economy': (
      'M30 9a7 7 0 1 0 14 0a7 7 0 1 0-14 0z',
      '#FFC857',
      'M6 8v32h36M12 32l8-9 7 5 9-11',
      Color(0xFFDDF3F6),
    ),
    'Science': (
      'M14 30h20l4 7a3 3 0 0 1-3 4H13a3 3 0 0 1-3-4z',
      '#F07A4A',
      'M18 6h12M20 6v12l-10 18a3 3 0 0 0 3 5h22a3 3 0 0 0 3-5L28 18V6',
      Color(0xFFFCE3D6),
    ),
    'Society': (
      'M6 40a10 10 0 0 1 20 0zM22 40a10 10 0 0 1 20 0z',
      '#FFC857',
      'M16 22a5 5 0 1 0 0-10a5 5 0 1 0 0 10zM32 22a5 5 0 1 0 0-10a5 5 0 1 0 0 10z',
      Color(0xFFFFF1CC),
    ),
    'Geopolitics': (
      'M24 6a18 18 0 1 0 0 36a18 18 0 1 0 0-36z',
      '#5FC4D2',
      'M24 6a18 18 0 1 0 0 36a18 18 0 1 0 0-36zM6 24h36M24 6c-7 6-7 30 0 36M24 6c7 6 7 30 0 36',
      Color(0xFFDDF3F6),
    ),
    'Environment': (
      'M10 38C8 20 20 8 40 8c0 20-12 32-30 30z',
      '#5DB87F',
      'M10 38L30 18',
      Color(0xFFD6F0E0),
    ),
    'Health': (
      'M24 41S7 31 7 18a8.5 8.5 0 0 1 17-3a8.5 8.5 0 0 1 17 3c0 13-17 23-17 23z',
      '#F07A4A',
      'M6 25h9l3-6 5 12 4-8 2 2h13',
      Color(0xFFFCE3D6),
    ),
    'Psychology': (
      'M14 8a10 10 0 0 1 18 1a9 9 0 0 1 8 14a9 9 0 0 1-12 10h-8a9 9 0 0 1-12-12a9 9 0 0 1 6-13z',
      '#F4B6C2',
      'M24 10v23M16 18c4 0 8 2 8 6M32 18c-4 0-8 2-8 6M20 33v9h8v-9',
      Color(0xFFFBE4E8),
    ),
    'Arts & culture': (
      'M24 6C13 6 6 13 6 22c0 8 6 12 12 12 3 0 4 2 4 4s2 4 6 4c8 0 14-9 14-20S35 6 24 6z',
      '#F09669',
      'M13 21a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0zM19 13a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0zM28 13a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0zM33 21a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0z',
      Color(0xFFFCE3D6),
    ),
    'Business': (
      'M6 16h36v22a3 3 0 0 1-3 3H9a3 3 0 0 1-3-3z',
      '#2A9DAD',
      'M18 16v-5a3 3 0 0 1 3-3h6a3 3 0 0 1 3 3v5M6 26h36',
      Color(0xFFDDF3F6),
    ),
    'Space': (
      'M24 4c8 6 10 16 6 28H18C14 20 16 10 24 4z',
      '#8E9BE0',
      'M18 26l-6 8h7M30 26l6 8h-7M21 37l3 6 3-6M24 14a3 3 0 1 0 0 6a3 3 0 1 0 0-6z',
      Color(0xFFE4E7F6),
    ),
    'Language': (
      'M10 8h20a4 4 0 0 1 4 4v12a4 4 0 0 1-4 4H18l-8 7v-7a4 4 0 0 1-4-4V12a4 4 0 0 1 4-4z',
      '#5FC4D2',
      'M13 15h14M13 21h9M38 18a4 4 0 0 1 4 4v10a4 4 0 0 1-4 4v6l-7-6h-9a4 4 0 0 1-4-4',
      Color(0xFFDDF3F6),
    ),
    'Philosophy': (
      'M24 6a12 12 0 0 0-7 22c2 2 3 4 3 6h8c0-2 1-4 3-6A12 12 0 0 0 24 6z',
      '#FFC857',
      'M19 39h10M21 44h6M24 28v-8M20 22l4-4 4 4',
      Color(0xFFFFF1CC),
    ),
    'Food': (
      'M6 24h36a18 16 0 0 1-36 0z',
      '#F09669',
      'M16 6c-3 4 3 6 0 10M24 4c-3 4 3 6 0 10M32 6c-3 4 3 6 0 10M14 43h20',
      Color(0xFFF3E4D8),
    ),
    'Sport': (
      'M24 6a18 18 0 1 0 0 36a18 18 0 1 0 0-36z',
      '#FFFFFF',
      'M24 6a18 18 0 1 0 0 36a18 18 0 1 0 0-36zM24 16l7 5-3 8h-8l-3-8zM24 6v10M31 21l10-3M28 29l5 9M20 29l-5 9M17 21l-10-3',
      Color(0xFFD6F0E0),
    ),
  };

  /// The theme's drawing; a theme without its own takes its world's.
  static String svg(String theme) {
    final art = _art[theme];
    if (art == null) return TopicWorld.of(theme).svg;
    final (fill, colour, line, _) = art;
    return '<svg viewBox="0 0 48 48"><path d="$fill" fill="$colour"/>'
        '<path d="$line" fill="none" stroke="#24323A" stroke-width="3" '
        'stroke-linecap="round" stroke-linejoin="round"/></svg>';
  }

  /// The soft colour behind the drawing.
  static Color background(String theme) =>
      _art[theme]?.$4 ?? TopicWorld.of(theme).background;
}

/// The rewards' drawings.
abstract final class Rewards {
  static const flame =
      '<svg viewBox="0 0 24 24"><path d="M12 2.5c1 3.6 6 5.8 6 11a6 6 0 0 1-12 0c0-2.8 1.5-4.6 2.8-5.8.3 2 1.3 3.1 2.8 3.4-.4-3.3-.8-6.1.4-8.6z" fill="#F07A4A"/>'
      '<path d="M12 12c.5 1.6 2.8 2.6 2.8 4.8a2.8 2.8 0 0 1-5.6 0c0-1.4.8-2.3 1.4-2.8.3.8.7 1.2 1.4 1.3-.2-1.3-.3-2.3 0-3.3z" fill="#FFC857"/></svg>';

  static const gem =
      '<svg viewBox="0 0 24 24"><path d="M7 3h10l4 6-9 12L3 9z" fill="#5FC4D2"/><path d="M3 9h18L12 21z" fill="#2A9DAD"/>'
      '<path d="M7 3l2 6 3-6 3 6 2-6" fill="none" stroke="#FFFFFF" stroke-width="1.4" stroke-linejoin="round" opacity=".7"/></svg>';

  /// A chest, gold once it can be opened, grey before.
  static String chest({required bool ready}) {
    final body = ready ? '#FFC857' : '#D9A06E';
    final lid = ready ? '#F0A830' : '#C4854F';
    final band = ready ? '#C9831A' : '#9A5E33';
    final lock = ready ? '#24323A' : '#FFC857';
    final sparkle = ready
        ? '<path d="M27 3l.9 2.1L30 6l-2.1.9L27 9l-.9-2.1L24 6l2.1-.9z" fill="#FFC857"/>'
              '<circle cx="5" cy="6" r="1.2" fill="#FFC857"/>'
        : '';
    return '<svg viewBox="0 0 32 32">'
        '<rect x="4" y="14" width="24" height="14" rx="3" fill="$body"/>'
        '<path d="M4 16c0-6 3-9 12-9s12 3 12 9z" fill="$lid"/>'
        '<rect x="4" y="15" width="24" height="2.5" fill="$band"/>'
        '<rect x="8" y="7.6" width="2.5" height="20.4" fill="$band"/>'
        '<rect x="21.5" y="7.6" width="2.5" height="20.4" fill="$band"/>'
        '<rect x="13.5" y="14" width="5" height="7" rx="1.5" fill="$lock"/>'
        '<circle cx="16" cy="17.2" r="1" fill="$body"/>'
        '$sparkle</svg>';
  }

  /// A chest already opened: its lid thrown back, empty.
  static const chestOpen =
      '<svg viewBox="0 0 32 32"><rect x="4" y="15" width="24" height="12" rx="3" fill="#FFC857"/>'
      '<path d="M5 13l3-8c6-2 12-2 16 0l3 8z" fill="#F0A830"/><rect x="4" y="15" width="24" height="3" fill="#C9831A"/></svg>';

  static const badge =
      '<svg viewBox="0 0 50 54"><path d="M14 36l-6 16 9-4 5 6 3-14zM36 36l6 16-9-4-5 6-3-14z" fill="#F07A4A"/>'
      '<circle cx="25" cy="22" r="20" fill="#5FC4D2"/><circle cx="25" cy="22" r="14" fill="#FFFFFF"/>'
      '<path d="M25 12c1 4 6 6 6 11a6 6 0 0 1-12 0c0-2.6 1.4-4.2 2.6-5.3.3 1.8 1.1 2.8 2.6 3.1-.4-3-.6-5.6.8-8.8z" fill="#5DB87F"/></svg>';

  /// A snowflake on ice: a day of the streak kept without practice.
  static const freeze =
      '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="10" fill="#DDF3F6"/>'
      '<path d="M12 5v14M5.9 8.5l12.2 7M5.9 15.5l12.2-7M10 6.5l2 2 2-2M10 17.5l2-2 2 2" fill="none" stroke="#2A9DAD" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>';
}

/// The scene behind today's challenge: a dusk sky, a peach sun, hills.
const challengeScene =
    '<svg viewBox="0 0 350 236" preserveAspectRatio="xMaxYMax slice">'
    '<rect width="350" height="236" fill="#17505A"/>'
    '<circle cx="292" cy="58" r="54" fill="#F09669" opacity=".18"/><circle cx="292" cy="58" r="38" fill="#F09669"/>'
    '<circle cx="214" cy="30" r="2.5" fill="#FFF1CC" opacity=".7"/><circle cx="244" cy="104" r="2" fill="#FFF1CC" opacity=".5"/>'
    '<circle cx="330" cy="122" r="2.5" fill="#FFF1CC" opacity=".8"/>'
    '<path d="M0 176c60-30 120-34 180-14s110 22 170-8v82H0z" fill="#1C6F7B"/>'
    '<path d="M0 204c70-22 140-20 210-2s100 14 140 2v34H0z" fill="#2A8A96"/></svg>';

/// The white die of the challenge, showing three.
const challengeDie =
    '<svg viewBox="0 0 54 54"><rect width="54" height="54" rx="14" fill="#FFFFFF"/>'
    '<circle cx="15" cy="15" r="4.5" fill="#24323A"/><circle cx="27" cy="27" r="4.5" fill="#F07A4A"/>'
    '<circle cx="39" cy="39" r="4.5" fill="#24323A"/></svg>';
