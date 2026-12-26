enum Headwear {
  none('Tự nhiên'),
  explorer('Thám hiểm'),
  blossom('Hoa đào'),
  leaf('Mầm xanh'),
  beret('Mũ nồi'),
  crown('Vương miện');

  const Headwear(this.label);
  final String label;
}

class Companion {
  const Companion({this.name = 'Cốm', this.hat = Headwear.explorer});
  static const maxNameLength = 16;
  final String name;
  final Headwear hat;
}

abstract interface class CompanionStore {
  Future<Companion> read();
  Future<void> write(Companion value);
}

class CustomizeCompanion {
  const CustomizeCompanion(this.store);
  final CompanionStore store;
  Future<Companion> load() => store.read();
  Future<void> save(String name, Headwear hat) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw const FormatException('Hãy đặt tên cho ếch.');
    if (trimmed.length > Companion.maxNameLength) {
      throw const FormatException('Tên tối đa 16 ký tự.');
    }
    return store.write(Companion(name: trimmed, hat: hat));
  }
}
