import 'package:flutter/material.dart';

import 'trace_catalog.dart';

/// A Learn topic: Trace Art pictures of one category, split into levels.
class LearnTopic {
  const LearnTopic(this.category, this.key, this.emojis, this.a, this.b,
      [this.pick]);
  final String category;
  final String key; // translation key of the name
  final List<String> emojis;
  final Color a;
  final Color b;

  /// Picture ids when this topic is not one catalog category.
  final List<String>? pick;

  List<TraceItem> get items => pick == null
      ? traceItemsFor(category)
      : [for (final id in pick!) traceItemById(id)];
}

const List<LearnTopic> kLearnTopics = [
  LearnTopic('animal', 'topicAnimal', ['🐻', '🐰', '🐢'], Color(0xFFFFE4C8),
      Color(0xFFFFF6EC)),
  LearnTopic('food', 'topicFood', ['🧁', '🍩', '🎂'], Color(0xFFFFF3C4),
      Color(0xFFFFFBE6), _food),
  LearnTopic('nature', 'topicNature', ['🌳', '🍄', '🌸'], Color(0xFFE5F8D4),
      Color(0xFFF4FFF0), _nature),
];

const List<String> _food = [
  'neon_donut',
  'neon_cupcake',
  'neon_ice_cream',
  'neon_pineapple',
  'neon_cherries',
  'neon_lollipop',
  'beginner_toast',
  'beginner_cherry',
  'cartoon_waffle_bear',
  'cartoon_avocado_buddy',
  'halloween_pizza',
  'halloween_spider_cupcake',
  'xmas_gingerbread',
  'xmas_cocoa',
  'xmas_candy_cane',
  'anime_bakery_girl',
  'anime_ramen_boy',
  'anime_chef_kid',
  'neon_tomato',
  'neon_rainbow_cone',
];

const List<String> _nature = [
  'beginner_mushroom',
  'beginner_earth',
  'beginner_starfish',
  'beginner_whale',
  'beginner_octopus',
  'cartoon_sprout_bug',
  'cartoon_leaf_witch',
  'anime_flower_fairy',
  'anime_forest_spirit',
  'neon_flower_ring',
  'neon_bouquet',
  'neon_dove',
  'xmas_tree',
  'xmas_snowflake',
  'xmas_snowman',
  'trending_cactus_elephant',
  'beginner_tiger',
  'animal_turtle',
  'animal_bunny',
  'animal_dolphin',
];

/// Pictures per level on a path.
const int kLessonsPerLevel = 4;

/// Level subtitles (translation keys), cycling after the last one.
const List<String> kLevelKeys = [
  'lvlWarmUp',
  'lvlShapes',
  'lvlTogether',
  'lvlDetails',
  'lvlScenes',
  'lvlColours',
  'lvlBig',
  'lvlMaster',
];

/// Index of the first lesson not finished yet (or the last one).
int currentLesson(LearnTopic t, Set<String> traced) {
  final items = t.items;
  for (var i = 0; i < items.length; i++) {
    if (!traced.contains(items[i].id)) return i;
  }
  return items.length - 1;
}

/// A lesson opens once the one before it is finished.
bool lessonOpen(LearnTopic t, int i, Set<String> traced) {
  final items = t.items;
  return i == 0 ||
      traced.contains(items[i].id) ||
      traced.contains(items[i - 1].id);
}

int doneIn(LearnTopic t, Set<String> traced) =>
    t.items.where((i) => traced.contains(i.id)).length;
