/// One photo of a place, with the credit line it has to carry.
class PlacePhoto {
  const PlacePhoto({required this.url, required this.articleTitle});

  /// Thumbnail URL from Wikipedia / Wikimedia Commons.
  final String url;

  /// The Wikipedia article the photo came from, used in the credit line.
  final String articleTitle;

  String get attribution => 'Photo: Wikipedia — $articleTitle';
}
