import 'dart:math';
import 'package:flutter/material.dart';

// Pablo tamamen koddan çizilir: 32x36 piksellik bir ızgara. Her stat vücudun bir bölgesini kademeli değiştirir:
// Bacak -> bacaklar, Güç -> kollar ve göğüs, ikisinin ortalaması -> göbek, Zindelik -> ten rengi,
// Enerji -> göz altları, Göz -> gözler, Beyin -> kafa çevresindeki yıldızlar. Ruh hali yüzü değiştirir.
class PabloAvatar extends StatelessWidget {
  final Map<String, int> levels; // statType -> seviye (1-5)
  final String? mood; // sick, happy, neutral, tired, strained, bored (sunucu hesaplar)
  final List equippedItems; // kuşanılmış UserInventory kayıtları
  final double size;

  const PabloAvatar({
    super.key,
    required this.levels,
    this.mood,
    this.equippedItems = const [],
    this.size = 140,
  });

  @override
  Widget build(BuildContext context) {
    final items = equippedItems
        .map((e) => e['item']?['assetUrl'])
        .whereType<String>()
        .where((url) => url.startsWith('pixel:'))
        .map((url) => url.substring(6))
        .toSet();

    return Semantics(
      image: true,
      label: 'Pablo karakteri',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _GridPainter(drawPablo(levels: levels, mood: mood, items: items))),
      ),
    );
  }
}

const gridWidth = 32, gridHeight = 36;

const _outline = Color(0xFF1A1A1A);
const _white = Color(0xFFFFFFFF);
const _shorts = Color(0xFF3949AB);
const _shoes = Color(0xFF5D4037);
const _blush = Color(0xFFF48FB1);
const _eyeBags = Color(0xFF9C8FB8);
const _redEye = Color(0xFFE57373);
const _brainStar = Color(0xFFFFA726);
const _energySpark = Color(0xFF42A5F5);

// Sprite harfleri: '#' çizgi, 'o' beyaz, ' ' saydam, diğerleri renk
const _palette = {
  '#': _outline,
  'o': _white,
  'y': Color(0xFFFFC107),
  'r': Color(0xFFE53935),
  'k': Color(0xFF37474F),
  'p': _blush,
};

// Bölgeler: sonraki öndedir; komşu bölgeyle sınırındaki çizgiyi öndeki çizer
enum _Part { head, torso, shorts, leg, shoe, arm }

// Ruh hali -> (göz, ağız). Gözler sol göz için; sağ göz aynalanır.
const _eyes = {
  'dot': ['##', '##'],
  'happy': [' ## ', '#  #'],
  'line': ['####'],
  'squint': ['##  ', '  ##', '##  '],
};
const _mouths = {
  'smile': ['#  #', ' ## '],
  'bigSmile': ['#    #', ' #  # ', '  ##  '],
  'flat': ['####'],
  'frown': [' ## ', '#  #'],
  'o': [' ## ', '#  #', ' ## '],
};
const _faces = {
  'happy': ('happy', 'bigSmile'),
  'neutral': ('dot', 'smile'),
  'tired': ('line', 'o'),
  'strained': ('squint', 'flat'),
  'bored': ('dot', 'frown'),
  'sick': ('line', 'frown'),
};

// Eşyalar: (sol sütun, üst satır, sprite)
const _hats = {
  'crown': (12, 0, ['#  ##  #', '#y#yy#y#', '#yyyyyy#', '#yryyry#', '########']),
  'pirate': (8, 0, [
    '     ######     ',
    '   ##kkkkkk##   ',
    '  #kkkkkkkkkk#  ',
    ' #kkkkkookkkkk# ',
    '#kkkkkkkkkkkkkk#',
    '################',
  ]),
  'bandana': (9, 5, ['##############  ', '#rrorrrrrorrr###', '##############rr#', '             #rr#']),
};
const _glasses = {
  'nerd': (10, 8, [' ####  #### ', '##  ####  ##', ' #  #  #  # ', ' ####  #### ']),
  'matrix': (10, 9, ['############', ' ####  #### ', '  ##    ##  ']),
};

const _sleepyZ = ['####', '  # ', ' #  ', '####'];
const _thermometer = ['   #', '  #r', ' #o ', '#o  '];

int _level(Map<String, int> levels, String stat) =>
    // Takibi hiç açılmamış stat karakteri zayıf göstermesin
    (levels[stat] ?? 2).clamp(1, 5);

// Izgarayı üretir: [satır][sütun], null saydam. Test edilebilsin diye widget'tan ayrı.
List<List<Color?>> drawPablo({required Map<String, int> levels, String? mood, Set<String> items = const {}}) {
  final legs = _level(levels, 'legs');
  final strength = _level(levels, 'strength');
  final energy = _level(levels, 'energy');
  final eyes = _level(levels, 'eyes');
  final brain = _level(levels, 'brain');
  final vitality = _level(levels, 'vitality');

  final parts = List.generate(gridHeight, (_) => List<_Part?>.filled(gridWidth, null));
  void mirrored(int x, int y, _Part part) {
    parts[y][x] = part;
    parts[y][gridWidth - 1 - x] = part;
  }

  // Kafa: elips
  for (var y = 3; y <= 14; y++) {
    for (var x = 0; x < 16; x++) {
      final dx = 16 - (x + 0.5), dy = (y + 0.5) - 9;
      if (pow(dx / 7.2, 2) + pow(dy / 6, 2) <= 1) mirrored(x, y, _Part.head);
    }
  }

  // Gövde: hareketsizlikte göbek çıkar, Güç'le göğüs genişler
  final belly = (4 - (legs + strength) / 2).round().clamp(0, 3);
  int halfWidth(int y) {
    if (y == 15) return 4;
    final bulge = (belly * sin(pi * (y - 15) / 10)).round();
    return 5 + bulge + (strength >= 4 && y <= 18 ? 1 : 0);
  }
  for (var y = 15; y <= 25; y++) {
    for (var x = 16 - halfWidth(y); x < 16; x++) {
      mirrored(x, y, _Part.torso);
    }
  }

  // Bacaklar (iç kenarları arasında 2 piksel boşluk), Bacak 4+ baldır
  final legWidth = const [2, 2, 3, 3, 4][legs - 1];
  final legLeft = 15 - legWidth;
  for (var y = 27; y <= 33; y++) {
    for (var x = legLeft; x <= 14; x++) {
      mirrored(x, y, _Part.leg);
    }
    if (legs >= 4 && (y == 29 || y == 30)) mirrored(legLeft - 1, y, _Part.leg);
  }
  for (var y = 34; y <= 35; y++) {
    for (var x = legLeft - 1; x <= 14; x++) {
      mirrored(x, y, _Part.shoe);
    }
  }

  // Şort: gövdenin altı ve bacakların üstü
  for (var y = 23; y <= 26; y++) {
    final half = y == 26 ? max(legWidth + 2, halfWidth(25) - 1) : halfWidth(y);
    for (var x = 16 - half; x < 16; x++) {
      mirrored(x, y, _Part.shorts);
    }
  }

  // Kollar gövdenin yanından iner, Güç'le kalınlaşır; 4+ pazı
  final armWidth = const [2, 2, 3, 3, 4][strength - 1];
  for (var y = 16; y <= 25; y++) {
    final edge = 16 - halfWidth(min(y, 25));
    for (var x = edge - armWidth; x < edge; x++) {
      mirrored(x, y, _Part.arm);
    }
    if (strength >= 4 && (y == 18 || y == 19)) mirrored(edge - armWidth - 1, y, _Part.arm);
  }

  // Ten: Zindelik arttıkça soluk renkten sağlıklı renge; hastayken yeşile çalar
  var skin = Color.lerp(const Color(0xFFE3D8CC), const Color(0xFFF2B98B), (vitality - 1) / 4)!;
  if (mood == 'sick') skin = Color.lerp(skin, const Color(0xFFA5D6A7), 0.6)!;
  Color fill(_Part part) => switch (part) {
        _Part.shorts => _shorts,
        _Part.shoe => _shoes,
        _ => skin,
      };

  final grid = List.generate(gridHeight, (_) => List<Color?>.filled(gridWidth, null));
  for (var y = 0; y < gridHeight; y++) {
    for (var x = 0; x < gridWidth; x++) {
      final part = parts[y][x];
      if (part == null) continue;
      bool isEdge(int nx, int ny) {
        if (nx < 0 || ny < 0 || nx >= gridWidth || ny >= gridHeight) return true;
        final other = parts[ny][nx];
        return other == null || other.index < part.index;
      }
      final edge = isEdge(x - 1, y) || isEdge(x + 1, y) || isEdge(x, y - 1) || isEdge(x, y + 1);
      grid[y][x] = edge ? _outline : fill(part);
    }
  }

  void put(int x, int y, Color color) {
    if (x >= 0 && y >= 0 && x < gridWidth && y < gridHeight) grid[y][x] = color;
  }
  void sprite(List<String> rows, int left, int top, {bool mirror = false}) {
    for (var y = 0; y < rows.length; y++) {
      for (var x = 0; x < rows[y].length; x++) {
        final color = _palette[rows[y][mirror ? rows[y].length - 1 - x : x]];
        if (color != null) put(left + x, top + y, color);
      }
    }
  }
  // Sprite'ı (cx, cy) noktasına ortalar
  void centered(List<String> rows, double cx, double cy, {bool mirror = false}) =>
      sprite(rows, (cx - rows.first.length / 2).round(), (cy - rows.length / 2).round(), mirror: mirror);

  // Güç 4+: göğüs ve karın çizgileri
  if (strength >= 4) {
    for (final x in [13, 14]) {
      put(x, 18, _outline);
      put(31 - x, 18, _outline);
    }
  }
  if (strength == 5) {
    for (final y in [20, 22]) {
      put(15, y, _outline);
      put(16, y, _outline);
    }
  }

  // Yüz
  final (eyeName, mouthName) = _faces[mood] ?? _faces['neutral']!;
  final eye = _eyes[eyeName]!;
  centered(eye, 13, 10);
  centered(eye, 19, 10, mirror: true);
  centered(_mouths[mouthName]!, 16, 12.5);

  // Göz statı: düşükse kızarık, yüksekse parlak
  if (eyes <= 2) {
    put(11, 10, _redEye);
    put(20, 10, _redEye);
  } else if (eyes >= 4 && eyeName == 'dot') {
    put(12, 9, _white);
    put(18, 9, _white);
  }
  // Enerji: düşükse göz altı morluğu, tamsa iki yanda kıvılcım
  if (energy <= 2) {
    for (final x in [12, 13]) {
      put(x, 11, _eyeBags);
      put(31 - x, 11, _eyeBags);
    }
  } else if (energy == 5) {
    for (final (x, y) in [(4, 19), (5, 20), (27, 19), (26, 20)]) {
      put(x, y, _energySpark);
    }
  }
  if (vitality >= 4) {
    put(11, 12, _blush);
    put(20, 12, _blush);
  }

  // Eşyalar (gözlük yüzün, şapka kafanın üstüne)
  for (final MapEntry(key: name, value: (left, top, rows)) in _glasses.entries) {
    if (items.contains(name)) sprite(rows, left, top);
  }
  for (final MapEntry(key: name, value: (left, top, rows)) in _hats.entries) {
    if (items.contains(name)) sprite(rows, left, top);
  }

  // Beyin 3+: kafa çevresinde 1-3 yıldız (üstteki şapka yoksa)
  final hasHat = _hats.keys.any(items.contains);
  final stars = [(4, 4), (27, 4), if (!hasHat) (16, 1)].take(max(0, brain - 2));
  for (final (x, y) in stars) {
    for (final (dx, dy) in [(0, 0), (-1, 0), (1, 0), (0, -1), (0, 1)]) {
      put(x + dx, y + dy, _brainStar);
    }
  }

  if (mood == 'tired') centered(_sleepyZ, 27, 8);
  if (mood == 'sick') sprite(_thermometer, 18, 12);
  return grid;
}

class _GridPainter extends CustomPainter {
  final List<List<Color?>> grid;

  _GridPainter(this.grid);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = min(size.width / gridWidth, size.height / gridHeight);
    final left = (size.width - cell * gridWidth) / 2;
    final top = (size.height - cell * gridHeight) / 2;
    final paint = Paint();
    for (var y = 0; y < gridHeight; y++) {
      for (var x = 0; x < gridWidth; x++) {
        final color = grid[y][x];
        if (color == null) continue;
        // +0.5: komşu kareler arasında ince boşluk kalmasın
        canvas.drawRect(Rect.fromLTWH(left + x * cell, top + y * cell, cell + 0.5, cell + 0.5), paint..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => true;
}
