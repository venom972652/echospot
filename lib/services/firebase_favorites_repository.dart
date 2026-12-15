import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/place.dart';
import 'favorites_repository.dart';

/// Firestore implementation of [FavoritesRepository] (collection `favorites`).
///
/// Each document is named `{uid}_{placeId}`, so a user cannot save the same
/// place twice and the security rules can check the owner from the document id.
class FirestoreFavoritesRepository implements FavoritesRepository {
  FirestoreFavoritesRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const String collectionName = 'favorites';

  CollectionReference<Map<String, dynamic>> get _favorites =>
      _firestore.collection(collectionName);

  String documentId(String userId, String placeId) => '${userId}_$placeId';

  @override
  Stream<List<Place>> watchFavorites(String userId) {
    return _favorites.where('userId', isEqualTo: userId).snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> snapshot) {
        return snapshot.docs
            .map((QueryDocumentSnapshot<Map<String, dynamic>> doc) {
              final Map<String, dynamic> data = doc.data();
              return Place(
                id: data['placeId'] as String? ?? '',
                name: data['placeName'] as String? ?? '',
                category: _categoryFromName(data['category'] as String?),
                latitude: _number(data['latitude']),
                longitude: _number(data['longitude']),
                tags: const <String, String>{},
              );
            })
            .toList();
      },
    );
  }

  @override
  Future<void> addFavorite(String userId, Place place) async {
    await _favorites.doc(documentId(userId, place.id)).set(
      <String, dynamic>{
        'userId': userId,
        'placeId': place.id,
        'placeName': place.name,
        'category': place.category.name,
        'latitude': place.latitude,
        'longitude': place.longitude,
        'createdAt': FieldValue.serverTimestamp(),
      },
    );
  }

  @override
  Future<void> removeFavorite(String userId, String placeId) async {
    await _favorites.doc(documentId(userId, placeId)).delete();
  }

  PlaceCategory _categoryFromName(String? name) {
    for (final PlaceCategory category in PlaceCategory.values) {
      if (category.name == name) {
        return category;
      }
    }
    return PlaceCategory.other;
  }

  double _number(Object? value) {
    if (value is num) {
      return value.toDouble();
    }
    return 0;
  }
}
