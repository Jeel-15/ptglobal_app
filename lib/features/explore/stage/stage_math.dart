import 'dart:math' as math;

/// How a curved stage looks. One engine draws every room; only these numbers
/// change (the way the reference gallery has ten styles).
class StageSpec {
  const StageSpec({
    this.step = .5,
    this.depth = .55,
    this.perspective = .0016,
    this.reach = 2,
    this.cardAspect = .78,
    this.viewport = .62,
    this.dim = .78,
    this.shrink = .1,
    this.turn = 1.2,
    this.focus = .06,
    this.lift = 0,
  });

  /// Angle between two neighbouring cards on the cylinder (radians).
  final double step;

  /// Cylinder radius as a multiple of the card width, per step angle: about
  /// 1.0 makes neighbouring cards just touch (no overlap, so nothing has to
  /// swap places while sliding). Smaller packs them tighter and they overlap.
  final double depth;

  /// Strength of the 3D perspective.
  final double perspective;

  /// Cards drawn on each side of the middle one.
  final int reach;

  /// Card width / height.
  final double cardAspect;

  /// Card width as a share of the stage width.
  final double viewport;

  /// How dark the farthest cards get (0 none … 1 black).
  final double dim;

  /// How much a card shrinks per step away from the middle.
  final double shrink;

  /// How far the side cards turn away (1 = follows the cylinder exactly).
  final double turn;

  /// How much bigger the middle card is than the rest (a soft pop).
  final double focus;

  /// How far the middle card rises (logical pixels), like a book lifted.
  final double lift;

  /// Wide cards, a deep curve: contests.
  static const cinematic = StageSpec(
    step: .5,
    depth: 1.0,
    cardAspect: .95,
    viewport: .62,
    reach: 3,
    shrink: .11,
  );

  /// Tall pictures: art and books.
  static const portrait = StageSpec(
    step: .52,
    depth: 1.0,
    cardAspect: .72,
    viewport: .5,
    reach: 3,
    shrink: .1,
  );

  /// Wide, almost flat strip: events.
  static const panorama = StageSpec(
    step: .3,
    depth: 1.0,
    perspective: .001,
    cardAspect: .9,
    viewport: .72,
    reach: 2,
    shrink: .06,
    dim: .7,
    turn: .8,
  );

  /// No 3D, just a dimmed strip: Reduce Motion and slow phones.
  StageSpec get flat => StageSpec(
    step: 0,
    depth: depth,
    perspective: 0,
    reach: 1,
    cardAspect: cardAspect,
    viewport: viewport,
    dim: dim,
    shrink: .08,
  );
}

/// Where one card sits for a given distance `d` (in cards) from the middle.
class StageFrame {
  const StageFrame({
    required this.x,
    required this.z,
    required this.turn,
    required this.scale,
    required this.dim,
    required this.opacity,
    this.rise = 0,
  });

  /// Sideways shift in logical pixels.
  final double x;

  /// Depth (negative = further away).
  final double z;

  /// Turn around the up axis (radians).
  final double turn;
  final double scale;

  /// 0 = full brightness … spec.dim = darkest.
  final double dim;
  final double opacity;

  /// Upward shift in logical pixels (negative y).
  final double rise;
}

abstract final class StageMath {
  /// The frame of a card `d` cards away from the middle, for a card
  /// `cardWidth` wide. [assemble] (0..1) pulls the whole strip together while
  /// it flies in.
  static StageFrame frame(
    double d,
    StageSpec s,
    double cardWidth, {
    double assemble = 1,
  }) {
    final a = d.abs();
    final fade = (1 - (a - s.reach).clamp(0.0, 1.0)).clamp(0.0, 1.0);
    final dim = (a * .5).clamp(0.0, 1.0) * s.dim;
    if (s.step == 0) {
      return StageFrame(
        x: d * cardWidth * 1.04,
        z: 0,
        turn: 0,
        scale: (1 - s.shrink * a).clamp(.6, 1.0),
        dim: a.clamp(0.0, 1.0) * s.dim,
        opacity: fade,
      );
    }
    // While flying in, the strip is wider, deeper and turned more.
    final fly = 1 - assemble;
    final theta = d * s.step * (1 + fly * .9);
    final r = cardWidth * s.depth / s.step.clamp(.2, 2);
    return StageFrame(
      x: r * math.sin(theta),
      z: r * (math.cos(theta) - 1) - fly * cardWidth * .9,
      // The outer edge swings away: the strip looks wrapped around the viewer.
      turn: -theta * s.turn,
      scale:
          (1 - s.shrink * a).clamp(.5, 1.0) + s.focus * (1 - a.clamp(0.0, 1.0)),
      dim: dim,
      opacity: fade * assemble.clamp(0.0, 1.0),
      rise: s.lift * (1 - a.clamp(0.0, 1.0)),
    );
  }

  /// The card nearest the middle for a fractional page.
  static int nearest(double page, int count) =>
      page.round().clamp(0, count <= 0 ? 0 : count - 1);

  /// The indices worth drawing for a fractional page, furthest first (so the
  /// middle card is painted last, on top).
  static List<int> visible(double page, int count, int reach) {
    final lo = (page - reach - 1).floor().clamp(0, count);
    final hi = (page + reach + 1).ceil().clamp(-1, count - 1);
    final out = [for (var i = lo; i <= hi; i++) i];
    out.sort((a, b) => (b - page).abs().compareTo((a - page).abs()));
    return out;
  }
}
