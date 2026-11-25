import 'package:flutter/material.dart';

// Pablo: vücut resmi (Bacak seviyesine göre) + üstüne koddan çizilen piksel katmanlar
// (ruh haline göre yüz, şapka, gözlük). Kendi çizimlerinle değiştirmek için sprite'ları düzenlemen yeterli.
class PabloAvatar extends StatelessWidget {
  final int legsLevel;
  final String? mood; // sick, happy, neutral, tired, strained, bored (sunucu hesaplar)
  final List equippedItems; // kuşanılmış UserInventory kayıtları
  final double size;

  const PabloAvatar({
    super.key,
    required this.legsLevel,
    this.mood,
    this.equippedItems = const [],
    this.size = 140,
  });

  @override
  Widget build(BuildContext context) {
    final body = _bodies[legsLevel < 2 ? 0 : (legsLevel == 2 ? 1 : 2)];
    final spriteKeys = equippedItems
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
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(body.asset, fit: BoxFit.contain),
            CustomPaint(painter: _PixelLayers(body, mood ?? 'neutral', spriteKeys)),
          ],
        ),
      ),
    );
  }
}

// Koordinatlar 1024x1024 resim uzayında, resimler ölçülerek bulundu.
class _Body {
  final String asset;
  final double unit; // resimdeki bir pikselin kenar uzunluğu
  final Offset leftEye, rightEye, mouth;
  final Rect faceRect; // çizilmiş orijinal yüzün silineceği alan
  final Offset headTop; // kafanın en üst noktası (ortası)
  final double headWidth;

  const _Body(this.asset, this.unit, this.leftEye, this.rightEye, this.mouth, this.faceRect, this.headTop, this.headWidth);
}

const _bodies = [
  _Body('assets/images/char_lvl_1.jpg', 14, Offset(414, 332), Offset(547, 332), Offset(481, 376),
      Rect.fromLTRB(390, 305, 575, 398), Offset(508, 226), 306),
  _Body('assets/images/char_lvl_2.jpg', 10, Offset(461, 442), Offset(553, 442), Offset(507, 470),
      Rect.fromLTRB(440, 425, 578, 484), Offset(512, 318), 224),
  _Body('assets/images/char_lvl_3.jpg', 12, Offset(493, 277), Offset(556, 277), Offset(524, 318),
      Rect.fromLTRB(462, 252, 575, 335), Offset(510, 172), 168),
];

// Sprite kuralları: '#' siyah, 'o' beyaz (alttakini kapatır), ' ' saydam
const _eyes = {
  'dot': ['##', '##'],
  'happy': [' # ', '# #'],
  'line': ['###'],
  'squint': ['##  ', '  ##', '##  '], // sağ göz için aynalanır: > <
};

const _mouths = {
  'smile': ['#   #', ' ### '],
  'bigSmile': ['#     #', ' #   # ', '  ###  '],
  'flat': ['####'],
  'frown': [' ### ', '#   #'],
  'o': [' # ', '# #', ' # '],
};

// ruh hali -> (göz, ağız)
const _faces = {
  'happy': ('happy', 'bigSmile'),
  'neutral': ('dot', 'smile'),
  'tired': ('line', 'o'),
  'strained': ('squint', 'flat'),
  'bored': ('dot', 'frown'),
  'sick': ('line', 'frown'),
};

const _sleepyZ = ['####', '  # ', ' #  ', '####'];
const _thermometer = ['   ##', '  #o#', ' #o# ', '##   '];

// Şapkalar: genişlik kafa genişliğinin oranı, alt kenar kafa tepesinden ne kadar aşağıda (kafa genişliği oranı)
const _hats = {
  'crown': (0.55, 0.08, ['#    #    #', '##  ###  ##', '#o##ooo##o#', '#ooooooooo#', '###########']),
  'pirate': (1.0, 0.12, [
    '    #######    ',
    '  ##ooooooo##  ',
    ' #oooo#o#oooo# ',
    '#oooooo#oooooo#',
    ' #oooo#o#oooo# ',
    '###############',
  ]),
  'bandana': (0.85, 0.22, ['##############', '#oooo#oo#oooo#', '##############']),
};

// Gözlükler: camların merkezi sprite'ın 3. ve 11. sütununda, gözlerin üstüne oturur
const _glasses = {
  'nerd': [' #####   ##### ', '#     ###     #', '#     # #     #', ' #####   ##### '],
  'matrix': ['###############', '###############', ' #####   ##### ', '  ###     ###  '],
};

class _PixelLayers extends CustomPainter {
  final _Body body;
  final String mood;
  final Set<String> spriteKeys;

  _PixelLayers(this.body, this.mood, this.spriteKeys);

  final _black = Paint()..color = Colors.black;
  final _white = Paint()..color = Colors.white;

  void _drawSprite(Canvas canvas, List<String> rows, Offset center, double cell, {bool mirror = false}) {
    final width = rows.map((r) => r.length).reduce((a, b) => a > b ? a : b);
    final topLeft = center - Offset(width * cell / 2, rows.length * cell / 2);
    for (var y = 0; y < rows.length; y++) {
      for (var x = 0; x < rows[y].length; x++) {
        final ch = rows[y][mirror ? rows[y].length - 1 - x : x];
        if (ch == ' ') continue;
        // +0.5: komşu kareler arasında ince boşluk kalmasın
        final rect = Rect.fromLTWH(topLeft.dx + x * cell, topLeft.dy + y * cell, cell + 0.5, cell + 0.5);
        canvas.drawRect(rect, ch == '#' ? _black : _white);
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 1024);

    // 1. Yüz: orijinal yüzü sil, ruh haline göre yenisini çiz
    final face = _faces[mood] ?? _faces['neutral']!;
    canvas.drawRect(body.faceRect, _white);
    final eye = _eyes[face.$1]!;
    _drawSprite(canvas, eye, body.leftEye, body.unit);
    _drawSprite(canvas, eye, body.rightEye, body.unit, mirror: true);
    _drawSprite(canvas, _mouths[face.$2]!, body.mouth, body.unit);

    // 2. Gözlük
    for (final entry in _glasses.entries) {
      if (!spriteKeys.contains(entry.key)) continue;
      final eyeSpan = body.rightEye.dx - body.leftEye.dx;
      final cell = eyeSpan / 8; // camlar arası 8 sütun
      final center = Offset((body.leftEye.dx + body.rightEye.dx) / 2, body.leftEye.dy);
      _drawSprite(canvas, entry.value, center, cell);
    }

    // 3. Şapka
    for (final entry in _hats.entries) {
      if (!spriteKeys.contains(entry.key)) continue;
      final (widthRatio, dropRatio, rows) = entry.value;
      final cell = body.headWidth * widthRatio / rows.first.length;
      final bottom = body.headTop.dy + body.headWidth * dropRatio;
      _drawSprite(canvas, rows, Offset(body.headTop.dx, bottom - rows.length * cell / 2), cell);
    }

    // 4. Hastaysa ağzında termometre, uykuluysa kafanın yanında Z
    if (mood == 'sick') {
      _drawSprite(canvas, _thermometer, body.mouth + Offset(body.unit * 4, -body.unit), body.unit);
    }
    if (mood == 'tired') {
      _drawSprite(canvas, _sleepyZ, body.headTop + Offset(body.headWidth * 0.6, 0), body.unit);
    }
  }

  @override
  bool shouldRepaint(_PixelLayers old) =>
      old.body != body || old.mood != mood || old.spriteKeys.length != spriteKeys.length || !old.spriteKeys.containsAll(spriteKeys);
}
