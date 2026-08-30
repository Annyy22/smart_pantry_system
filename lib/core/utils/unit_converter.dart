class UnitConverter {
  static const Map<String, double> _ratios = {
    'g': 1.0,
    'kg': 1000.0,
    'ml': 1.0,
    'l': 1000.0,
    'piece': 1.0,
    'unit': 1.0,
    'tbsp': 15.0,
    'tsp': 5.0,
    'cup': 240.0,
  };

  static double toBase(double quantity, String unit) {
    final u = unit.toLowerCase().trim();
    return quantity * (_ratios[u] ?? 1.0);
  }

  static bool isCompatible(String unitA, String unitB) {
    final a = unitA.toLowerCase().trim();
    final b = unitB.toLowerCase().trim();
    if (a == b) return true;

    final weight = {'g', 'kg'};
    final volume = {'ml', 'l', 'tbsp', 'tsp', 'cup'};

    if (weight.contains(a) && weight.contains(b)) return true;
    if (volume.contains(a) && volume.contains(b)) return true;

    return false;
  }
}
