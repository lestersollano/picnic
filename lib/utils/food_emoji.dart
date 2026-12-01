/// First keyword found in an item's name wins, so the more specific foods are
/// listed before the generic ones they contain.
const Map<String, String> _foodEmojis = <String, String>{
  'egg': '\u{1F95A}',
  'milk': '\u{1F95B}',
  'cheese': '\u{1F9C0}',
  'butter': '\u{1F9C8}',
  'yogurt': '\u{1F95B}',
  'pepper': '\u{1FAD1}',
  'onion': '\u{1F9C5}',
  'garlic': '\u{1F9C4}',
  'tomato': '\u{1F345}',
  'spinach': '\u{1F96C}',
  'lettuce': '\u{1F96C}',
  'cabbage': '\u{1F96C}',
  'broccoli': '\u{1F966}',
  'mushroom': '\u{1F344}',
  'cucumber': '\u{1F952}',
  'carrot': '\u{1F955}',
  'potato': '\u{1F954}',
  'corn': '\u{1F33D}',
  'avocado': '\u{1F951}',
  'rice': '\u{1F35A}',
  'pasta': '\u{1F35D}',
  'noodle': '\u{1F35C}',
  'bread': '\u{1F35E}',
  'lemon': '\u{1F34B}',
  'lime': '\u{1F34B}',
  'orange': '\u{1F34A}',
  'apple': '\u{1F34E}',
  'banana': '\u{1F34C}',
  'grape': '\u{1F347}',
  'watermelon': '\u{1F349}',
  'pineapple': '\u{1F34D}',
  'mango': '\u{1F96D}',
  'strawberry': '\u{1F353}',
  'berry': '\u{1F353}',
  'chicken': '\u{1F357}',
  'beef': '\u{1F969}',
  'steak': '\u{1F969}',
  'pork': '\u{1F416}',
  'bacon': '\u{1F953}',
  'fish': '\u{1F41F}',
  'salmon': '\u{1F41F}',
  'shrimp': '\u{1F990}',
  'bean': '\u{1FAD8}',
  'tofu': '\u{1FAD8}',
  'honey': '\u{1F36F}',
  'chocolate': '\u{1F36B}',
  'coffee': '\u{2615}',
};

/// The food emoji for [name], falling back to a neutral plate for anything that
/// isn't mapped yet.
String foodEmojiFor(String name) {
  final String lower = name.toLowerCase();
  for (final MapEntry<String, String> entry in _foodEmojis.entries) {
    if (lower.contains(entry.key)) return entry.value;
  }
  return '\u{1F37D}\u{FE0F}';
}
