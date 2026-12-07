import 'dt_catalog.dart';
import 'trace_catalog.dart';

const Set<String> _skip = {
  'dt', 'beginner', 'animal', 'cartoon', 'anime', 'halloween', 'xmas',
  'trending', 'neon', 'food', 'popular', 'seasonal', 'plant', 'kpop',
  'worldcup',
};

/// Readable name from an art id: 'dt_food_icecream_a' → 'Icecream'.
String artName(String id) {
  final words = id
      .split('_')
      .where((w) => w.length > 1 && !_skip.contains(w))
      .map((w) => w[0].toUpperCase() + w.substring(1))
      .toList();
  return words.isEmpty ? id : words.join(' ');
}

/// Name of a Draw Together picture: 'Toast & Cocoa'.
String dtName(DtTemplate t) {
  final a = artName(t.left);
  final b = artName(t.right);
  return a == b ? a : '$a & $b';
}

/// Name of a Trace Art picture: 'beginner_pumpkin' → 'Pumpkin'.
String traceName(TraceItem item) => artName(item.id);
