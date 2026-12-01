import 'food_item.dart';

/// One fridge photo saved from a scan. [imageUrl] is already a URL the app can
/// load (S3 references are resolved by the API).
class FridgePhoto {
  const FridgePhoto({required this.id, required this.imageUrl});

  final String id;
  final String imageUrl;

  factory FridgePhoto.fromJson(Map<String, dynamic> json) {
    return FridgePhoto(
      id: json['id'] as String? ?? '',
      imageUrl: json['imageUrl'] as String? ?? '',
    );
  }
}

/// The signed-in user's current fridge: saved items and recent photos.
class FridgeState {
  const FridgeState({required this.items, required this.photos});

  const FridgeState.empty()
    : items = const <FoodItem>[],
      photos = const <FridgePhoto>[];

  final List<FoodItem> items;
  final List<FridgePhoto> photos;

  factory FridgeState.fromJson(Map<String, dynamic> json) {
    final List<dynamic> items = json['items'] as List<dynamic>? ?? <dynamic>[];
    final List<dynamic> photos =
        json['photos'] as List<dynamic>? ?? <dynamic>[];
    return FridgeState(
      items: items
          .map(
            (dynamic e) => FoodItem(
              name: (e as Map<String, dynamic>)['name'] as String? ?? '',
              confidence: 'high',
            ),
          )
          .where((FoodItem item) => item.name.trim().isNotEmpty)
          .toList(growable: false),
      photos: photos
          .map((dynamic e) => FridgePhoto.fromJson(e as Map<String, dynamic>))
          .where((FridgePhoto photo) => photo.imageUrl.trim().isNotEmpty)
          .toList(growable: false),
    );
  }
}
