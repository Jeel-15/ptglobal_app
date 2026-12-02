import '../../core/config/env.dart';
import '../../core/util/json.dart';

/// "Winner · #1", "Apply to buy" or nothing: how the exhibition marks a piece.
String? artBadge({
  required bool isWinner,
  int? rank,
  required bool auctionLive,
}) {
  if (isWinner) return rank != null ? 'Winner · #$rank' : 'Winner';
  return auctionLive ? 'Apply to buy' : null;
}

/// One piece as the gallery wall shows it.
class ArtCard {
  const ArtCard({
    required this.uuid,
    required this.title,
    required this.student,
    this.imageUrl,
    this.typeLabel,
    this.isWinner = false,
    this.winnerRank,
    this.auctionLive = false,
    this.likes = 0,
  });

  factory ArtCard.fromJson(Map<String, dynamic> j) => ArtCard(
    uuid: asStr(j['uuid']) ?? '',
    title: asStr(j['title']) ?? '',
    student: asStr(j['student']) ?? '',
    imageUrl: Env.media(asStr(j['image_url'])),
    typeLabel: asStr(j['type_label']),
    isWinner: asBool(j['is_winner']),
    winnerRank: asInt(j['winner_rank']),
    auctionLive: asBool(j['auction_live']),
    likes: asInt(j['like_count']) ?? 0,
  );

  final String uuid;
  final String title;
  final String student;
  final String? imageUrl;
  final String? typeLabel;
  final bool isWinner;
  final int? winnerRank;
  final bool auctionLive;
  final int likes;

  String? get badge =>
      artBadge(isWinner: isWinner, rank: winnerRank, auctionLive: auctionLive);
}

class ArtAuction {
  const ArtAuction({this.endsAt, this.note});
  final String? endsAt;
  final String? note;
}

/// The artwork page: the piece, who made it, and how to apply to buy it.
class Artwork {
  const Artwork({
    required this.title,
    required this.artist,
    this.imageUrl,
    this.shareUrl = '',
    this.typeLabel,
    this.campus,
    this.contest,
    this.reference,
    this.views = 0,
    this.likes = 0,
    this.shares = 0,
    this.liked = false,
    this.canLike = false,
    this.isWinner = false,
    this.winnerRank,
    this.auctionLive = false,
    this.auction,
  });

  factory Artwork.fromJson(Map<String, dynamic> j) {
    final a = asMap(j['auction']);
    return Artwork(
      title: asStr(j['title']) ?? '',
      artist: asStr(j['artist']) ?? '',
      imageUrl: Env.media(asStr(j['image_url'])),
      shareUrl: asStr(j['share_url']) ?? '',
      typeLabel: asStr(j['type_label']),
      campus: asStr(j['campus']),
      contest: asStr(j['contest']),
      reference: asStr(j['reference']),
      views: asInt(j['views_count']) ?? 0,
      likes: asInt(j['like_count']) ?? 0,
      shares: asInt(j['shares_count']) ?? 0,
      liked: asBool(j['liked']),
      canLike: asBool(j['can_like']),
      isWinner: asBool(j['is_winner']),
      winnerRank: asInt(j['winner_rank']),
      auctionLive: asBool(j['auction_live']),
      auction: a.isEmpty
          ? null
          : ArtAuction(endsAt: asStr(a['ends_at']), note: asStr(a['note'])),
    );
  }

  final String title;
  final String artist;
  final String? imageUrl;
  final String shareUrl;
  final String? typeLabel;
  final String? campus;
  final String? contest;
  final String? reference;
  final int views;
  final int likes;
  final int shares;
  final bool liked;
  final bool canLike;
  final bool isWinner;
  final int? winnerRank;
  final bool auctionLive;
  final ArtAuction? auction;

  String? get badge =>
      artBadge(isWinner: isWinner, rank: winnerRank, auctionLive: auctionLive);
}
