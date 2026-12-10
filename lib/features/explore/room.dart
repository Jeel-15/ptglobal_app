import 'package:flutter/material.dart';

import 'stage/stage_math.dart';

/// How a room is shown.
enum RoomKind {
  /// Cards on a curved wall.
  stage,

  /// Pictures floating on a wall you drag around.
  wall,

  /// Books on a shelf; pull one out to look.
  shelf,
}

/// How one card looks.
enum Face { poster, ticket, read, book }

/// One thing Explore can show, whatever it is.
class ExploreItem {
  const ExploreItem({
    required this.id,
    required this.title,
    this.meta = '',
    this.image,
    this.badge,
    this.date,
    this.cta = 'Open',
    this.payload,
  });
  final String id;
  final String title;

  /// A short line under the title ("Quiz · Free").
  final String meta;
  final String? image;

  /// A small label on the card ("Registered", "Winner").
  final String? badge;
  final DateTime? date;

  /// The button text for this item.
  final String cta;

  /// The thing behind it (a contest, an event, …).
  final Object? payload;
}

/// One room of Explore.
class RoomDef {
  const RoomDef({
    required this.id,
    required this.label,
    required this.items,
    required this.onOpen,
    this.kind = RoomKind.stage,
    this.spec = StageSpec.cinematic,
    this.face = Face.poster,
    this.onMore,
    this.moreLabel,
  });
  final String id;
  final String label;
  final List<ExploreItem> items;
  final void Function(ExploreItem) onOpen;
  final RoomKind kind;
  final StageSpec spec;
  final Face face;

  /// "All contests" and what it opens.
  final VoidCallback? onMore;
  final String? moreLabel;
}
