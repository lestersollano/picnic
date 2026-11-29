import 'dart:typed_data';

import '../data/fake_recipes.dart';
import '../models/food_item.dart';
import '../models/recipe.dart';

const Duration kFakeDelay = Duration(milliseconds: 5000);

const List<String> _fakeItemNames = <String>[
  'eggs',
  'milk',
  'cheddar cheese',
  'butter',
  'bell pepper',
  'onion',
  'garlic',
  'tomatoes',
  'spinach',
];
const Set<String> _fakeLowConfidence = <String>{
  'spinach',
  'cooked rice (leftover)',
  'lemons',
};

Future<List<FoodItem>> detectFridgeItems(List<Uint8List> photos) async {
  await Future<void>.delayed(kFakeDelay);
  return _fakeItemNames
      .map(
        (n) => FoodItem(
          name: n,
          confidence: _fakeLowConfidence.contains(n) ? 'low' : 'high',
        ),
      )
      .toList();
}

Future<RecipeResult> generateRecipes(List<FoodItem> items) async {
  await Future<void>.delayed(kFakeDelay);
  return const RecipeResult(
    canMakeNow: fakeCanMakeNow,
    needToBuy: fakeNeedToBuy,
  );
}
