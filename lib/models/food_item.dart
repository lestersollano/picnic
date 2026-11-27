class FoodItem {
  FoodItem({
    required this.name,
    this.category = 'unknown',
    this.confidence = 'low',
    this.isDeleted = false,
  });
  String name;
  String category;
  String confidence;
  bool isDeleted;

  FoodItem copy() => FoodItem(
    name: name,
    category: category,
    confidence: confidence,
    isDeleted: isDeleted,
  );
}
