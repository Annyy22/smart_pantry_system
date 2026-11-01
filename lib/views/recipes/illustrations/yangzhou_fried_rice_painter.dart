import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A complete, recipe-specific picture-book illustration for Yangzhou Fried Rice.
/// All artwork is drawn locally: it does not depend on network image generation.
class YangzhouFriedRicePainter extends CustomPainter {
  const YangzhouFriedRicePainter({required this.stepIndex, this.progress = 1});
  final int stepIndex;
  final double progress;

  static const ink = Color(0xFF49382D);
  static const wood = Color(0xFFE8C99F);
  static const cream = Color(0xFFFFF8ED);
  static const orange = Color(0xFFE98232);
  static const green = Color(0xFF76A85B);
  static const ham = Color(0xFFE99B91);
  static const egg = Color(0xFFFFC94F);

  Paint p(Color color, {double stroke = 0, PaintingStyle style = PaintingStyle.fill}) =>
      Paint()..color = color..style = style..strokeWidth = stroke
        ..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
  void line(Canvas c, Offset a, Offset b, Color color, [double width = 3]) =>
      c.drawLine(a, b, p(color, stroke: width));
  void oval(Canvas c, Rect r, Color color, {Color? border, double width = 2}) {
    c.drawOval(r, p(color));
    if (border != null) c.drawOval(r, p(border, stroke: width, style: PaintingStyle.stroke));
  }
  void rr(Canvas c, Rect r, double radius, Color color, {Color? border}) {
    final shape = RRect.fromRectAndRadius(r, Radius.circular(radius));
    c.drawRRect(shape, p(color));
    if (border != null) c.drawRRect(shape, p(border, stroke: 2, style: PaintingStyle.stroke));
  }
  void text(Canvas c, String value, Offset at, {double size = 12}) {
    final tp = TextPainter(
      text: TextSpan(text: value, style: TextStyle(color: ink, fontSize: size,
        fontWeight: FontWeight.w900, letterSpacing: 1.1)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, at);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 420, size.height / 300);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 420, 300), p(cream));
    // Soft tiled wall and warm countertop.
    for (var x = 0; x <= 420; x += 70) line(canvas, Offset(x.toDouble(), 0), Offset(x.toDouble(), 155), const Color(0xFFEADCCB), 1);
    for (var y = 35; y <= 155; y += 38) line(canvas, Offset(0, y.toDouble()), Offset(420, y.toDouble()), const Color(0xFFEADCCB), 1);
    rr(canvas, const Rect.fromLTWH(0, 155, 420, 145), 0, wood);
    line(canvas, const Offset(0, 155), const Offset(420, 155), const Color(0xFFAD8058), 3);
    switch (stepIndex.clamp(0, 4)) {
      case 0: _coatRiceAndBeatEggs(canvas); break;
      case 1: _scrambleEggsAndSetAside(canvas); break;
      case 2: _fryPrawnsAndVegetables(canvas); break;
      case 3: _fryRice(canvas); break;
      case 4: _combineSeasonAndFinish(canvas); break;
    }
    text(canvas, const [
      'COAT COLD RICE WITH YOLK + BEAT EGGS',
      'SCRAMBLE EGGS AND SET ASIDE',
      'FRY PRAWNS, HAM, CARROT AND PEAS',
      'TOSS RICE OVER HIGH HEAT',
      'RETURN FILLING, SEASON AND FINISH',
    ][stepIndex.clamp(0, 4).toInt()], const Offset(14, 12), size: 10);
    // Subtle paper speckles.
    for (var i = 0; i < 35; i++) {
      final x = (i * 73 % 410).toDouble(), y = (i * 47 % 290).toDouble();
      canvas.drawCircle(Offset(x, y), 0.7, p(const Color(0x1F9A795A)));
    }
    canvas.restore();
  }

  // Step 1 follows the database instruction: yolks coat every grain;
  // remaining eggs are beaten separately.
  void _coatRiceAndBeatEggs(Canvas c) {
    rr(c, const Rect.fromLTWH(28, 80, 185, 176), 22, const Color(0xFFD5A36E), border: ink);
    text(c, 'COLD COOKED RICE', const Offset(47, 91), size: 9);
    _rice(c, 118, 183);
    // Two yolks being rubbed through the rice, shown as distinct golden streaks.
    for (var i = 0; i < 2; i++) {
      oval(c, Rect.fromCenter(center: Offset(87 + i * 58.0, 157 + i * 7.0), width: 22, height: 16), egg, border: const Color(0xFFD99A2E));
    }
    for (var i = 0; i < 8; i++) {
      line(c, Offset(62 + i * 12.0, 205), Offset(70 + i * 12.0, 218), const Color(0xFFE8B94E), 2);
    }
    _hand(c, 46, 158, 1);
    // Separate bowl: the remaining eggs are beaten, not mixed into the rice yet.
    oval(c, const Rect.fromLTWH(244, 143, 148, 82), const Color(0xFFB9D0D0), border: ink, width: 3);
    oval(c, const Rect.fromLTWH(255, 147, 126, 35), const Color(0xFFFFE5A0), border: const Color(0xFFD6A14B));
    _egg(c, 280, 116); _egg(c, 326, 116);
    line(c, const Offset(304, 112), const Offset(350, 188), const Color(0xFF805333), 4);
    line(c, const Offset(314, 108), const Offset(360, 184), const Color(0xFF805333), 4);
    text(c, 'BEAT SEPARATELY', const Offset(260, 237), size: 9);
  }

  // Step 2: eggs are cooked until just set, broken into pieces, then moved
  // to a separate holding plate.
  void _scrambleEggsAndSetAside(Canvas c) {
    _wok(c, 190, 208);
    oval(c, const Rect.fromLTWH(105, 160, 170, 47), const Color(0xFFFFD15B), border: const Color(0xFFD99B32));
    _eggCurds(c, 188, 183);
    _spatula(c, 305, 100, 222, 188);
    _flames(c); _steam(c, 130, 125);
    // Holding plate with cooked egg curds.
    oval(c, const Rect.fromLTWH(286, 56, 112, 58), const Color(0xFFE6E9E4), border: ink);
    for (var i=0;i<7;i++) oval(c,Rect.fromCenter(center:Offset(310+(i%3)*20.0,76+(i~/3)*12.0),width:17,height:10),egg,border:const Color(0xFFD99B32));
    text(c, 'SET ASIDE', const Offset(307, 123), size: 9);
  }

  // Step 3: prawns first, then diced ham, carrot and peas. Spring onion is
  // deliberately held back for the final garnish in the database instruction.
  void _fryPrawnsAndVegetables(Canvas c) {
    // Four clearly separated ingredient callouts make each food recognizable
    // before the user looks into the wok.
    _ingredientTile(c, 8, 42, 'PRAWNS');
    _prawns(c, 20, 72, scale: .43);
    _ingredientTile(c, 111, 42, 'HAM');
    _ham(c, 127, 75);
    _ingredientTile(c, 212, 42, 'CARROT');
    _carrots(c, 226, 73);
    _ingredientTile(c, 313, 42, 'PEAS');
    _peas(c, 329, 72);

    // Main cooking scene: show the burner flame first, then the deep wok,
    // so the flame reads as heat beneath the pan rather than decoration.
    _flames(c);
    _wok(c, 210, 211);
    _prawns(c, 118, 177, scale: .83);
    _carrots(c, 183, 188);
    _ham(c, 239, 190);
    _peas(c, 291, 178);
    _steam(c, 143, 126);
    _spatula(c, 354, 119, 263, 190);
    text(c, 'STIR-FRY THE FILLING', const Offset(139, 278), size: 10);
  }

  void _ingredientTile(Canvas c, double x, double y, String label) {
    rr(c, Rect.fromLTWH(x, y, 96, 82), 12, const Color(0xFFFFFCF5), border: const Color(0xFFB99B7C));
    text(c, label, Offset(x + 8, y + 7), size: 8);
  }

  // Step 4: only the rice is in the wok; vigorous high-heat tossing is the
  // key action described by the recipe.
  void _fryRice(Canvas c) {
    _wok(c, 210, 218);
    _rice(c, 205, 194);
    _spatula(c, 312, 100, 230, 190);
    // Motion arcs and a few airborne grains make the tossing action legible.
    for (var i=0;i<3;i++) {
      final path=Path()..moveTo(110+i*20.0,150-i*5.0)..quadraticBezierTo(195+i*10.0,90-i*8.0,270+i*12.0,150-i*3.0);
      c.drawPath(path,p(const Color(0xFFD7A36B),stroke:2,style:PaintingStyle.stroke));
    }
    for(var i=0;i<9;i++) oval(c,Rect.fromCenter(center:Offset(128+i*18.0,130-math.sin(i*.8)*18),width:7,height:4),const Color(0xFFFFF4D7));
    _flames(c); _steam(c, 145, 125);
    text(c, 'HIGH HEAT · 3 MIN', const Offset(155, 274), size: 10);
  }

  // Step 5: return egg and prawn/vegetable filling, add Shaoxing wine and
  // light soy, season, toss briefly, then scatter spring onion.
  void _combineSeasonAndFinish(Canvas c) {
    _wok(c, 210, 218);
    _friedRice(c, 205, 194);
    _prawns(c, 145, 184, scale: .58);
    _eggCurds(c, 205, 184);
    _carrots(c, 158, 205); _ham(c, 225, 203); _peas(c, 285, 190);
    // Shaoxing wine and light soy bottles with separate pouring streams.
    rr(c, const Rect.fromLTWH(28, 65, 35, 83), 7, const Color(0xFFC98D4F), border: ink);
    rr(c, const Rect.fromLTWH(39, 53, 13, 17), 3, const Color(0xFF8A5A32), border: ink);
    text(c, 'WINE', const Offset(25, 154), size: 8);
    rr(c, const Rect.fromLTWH(78, 72, 35, 76), 7, const Color(0xFF684027), border: ink);
    rr(c, const Rect.fromLTWH(89, 59, 13, 17), 3, const Color(0xFF9A7046), border: ink);
    text(c, 'SOY', const Offset(83, 154), size: 8);
    line(c, const Offset(62, 140), const Offset(166, 184), const Color(0xFFC58A43), 3);
    line(c, const Offset(112, 140), const Offset(181, 185), const Color(0xFF704126), 3);
    _scallions(c, 295, 117);
    _spatula(c, 330, 98, 235, 192);
    _flames(c); _steam(c, 130, 120);
    text(c, 'SPRING ONION LAST', const Offset(274, 153), size: 8);
  }

  void _prawns(Canvas c, double x, double y, {double scale = 1}) {
    c.save();
    c.translate(x, y);
    c.scale(scale);
    for (var i = 0; i < 3; i++) {
      final dx = (i % 2) * 52.0, dy = (i ~/ 2) * 32.0;
      // Curved segmented shrimp body with a distinct fan tail and antennae.
      final body = Path()
        ..moveTo(dx + 3, dy + 17)
        ..quadraticBezierTo(dx + 2, dy - 2, dx + 24, dy)
        ..quadraticBezierTo(dx + 51, dy + 3, dx + 43, dy + 24)
        ..quadraticBezierTo(dx + 30, dy + 39, dx + 12, dy + 29)
        ..quadraticBezierTo(dx + 3, dy + 25, dx + 3, dy + 17)
        ..close();
      c.drawPath(body, p(const Color(0xFFF08B68)));
      c.drawPath(body, p(const Color(0xFF914C3C), stroke: 2.5, style: PaintingStyle.stroke));
      for (var s = 0; s < 4; s++) {
        line(c, Offset(dx + 13 + s * 7.0, dy + 3 + s * 1.2),
            Offset(dx + 10 + s * 7.0, dy + 27 - s * .5), const Color(0xFFFFD0B6), 2);
      }
      final tail = Path()
        ..moveTo(dx + 5, dy + 17)
        ..lineTo(dx - 8, dy + 7)
        ..lineTo(dx - 5, dy + 18)
        ..lineTo(dx - 9, dy + 29)
        ..close();
      c.drawPath(tail, p(const Color(0xFFE77759)));
      c.drawPath(tail, p(const Color(0xFF914C3C), stroke: 1.8, style: PaintingStyle.stroke));
      oval(c, Rect.fromCircle(center: Offset(dx + 37, dy + 9), radius: 2.2), ink);
      line(c, Offset(dx + 39, dy + 5), Offset(dx + 52, dy - 5), const Color(0xFF914C3C), 1.2);
    }
    c.restore();
  }

  void _wash(Canvas c) {
    rr(c, const Rect.fromLTWH(55, 155, 300, 112), 25, const Color(0xFFB9C7C6), border: ink);
    rr(c, const Rect.fromLTWH(72, 165, 266, 88), 22, const Color(0xFFE7EEEE), border: const Color(0xFF829492));
    // Faucet.
    line(c, const Offset(278, 150), const Offset(278, 65), const Color(0xFF75817F), 14);
    line(c, const Offset(278, 65), const Offset(335, 65), const Color(0xFF75817F), 14);
    line(c, const Offset(278, 150), const Offset(278, 65), const Color(0xFFD9E0DC), 7);
    for (var i=0;i<5;i++) line(c, Offset(280+i*5.0, 83), Offset(260+i*5.0, 185), const Color(0xFF76BBD4), 2.5);
    _colander(c, 190, 198, true);
    _hand(c, 85, 180, 1); _hand(c, 276, 195, -1);
    for (var i=0;i<6;i++) oval(c, Rect.fromCenter(center: Offset(250+i*10.0, 225+(i%2)*8), width: 5, height: 8), const Color(0xFF79C2D8));
  }
  void _beat(Canvas c) {
    _egg(c, 78, 210); _egg(c, 116, 216);
    oval(c, const Rect.fromLTWH(138, 158, 170, 95), const Color(0xFFB9D0D0), border: ink, width: 3);
    oval(c, const Rect.fromLTWH(150, 160, 146, 40), egg, border: const Color(0xFFD89B37));
    for(var i=0;i<4;i++) {
      final a = i * .55;
      line(c, Offset(220+math.cos(a)*8, 168+math.sin(a)*6), Offset(250+math.cos(a)*25, 210+math.sin(a)*12), const Color(0xFF8A603D), 3);
    }
    _hand(c, 285, 105, -1);
    for(var i=0;i<3;i++) oval(c, Rect.fromCenter(center: Offset(210+i*14.0, 192), width: 28, height: 7), const Color(0xFFFFE38A));
  }
  void _chop(Canvas c) {
    rr(c, const Rect.fromLTWH(35, 130, 350, 140), 20, const Color(0xFFD5A36E), border: ink);
    rr(c, const Rect.fromLTWH(46, 140, 328, 120), 14, const Color(0xFFF0D5AA), border: const Color(0xFFB78250));
    _carrots(c, 105, 190); _ham(c, 215, 185); _peas(c, 315, 190); _scallions(c, 110, 150);
    // Knife with visible blade and handle.
    final blade=Path()..moveTo(240,145)..lineTo(333,115)..lineTo(347,129)..lineTo(258,164)..close();
    c.drawPath(blade,p(const Color(0xFFDDE3E1))); c.drawPath(blade,p(ink,stroke:2,style:PaintingStyle.stroke));
    line(c,const Offset(337,123),const Offset(376,110),const Color(0xFF62432E),12);
  }
  void _scramble(Canvas c) {
    _wok(c, 205, 213); _eggCurds(c, 205, 195); _spatula(c, 295, 105, 220, 190); _flames(c);
    _steam(c, 150, 130);
  }
  void _stirFilling(Canvas c) {
    _wok(c, 205, 213); _carrots(c, 150, 190); _ham(c, 215, 190); _peas(c, 265, 185);
    _scallions(c, 175, 174); _spatula(c, 300, 100, 225, 190); _flames(c); _steam(c, 145, 126);
  }
  void _addRice(Canvas c) {
    _wok(c, 205, 215); _carrots(c, 155, 210); _ham(c, 220, 210); _peas(c, 270, 205);
    _riceBowl(c, 83, 90); 
    for(var i=0;i<15;i++) {
      final t=i/14;
      oval(c,Rect.fromCenter(center:Offset(125+t*65,120+t*67+math.sin(i*2.0)*6),width:7,height:5),const Color(0xFFFFF4D7));
    }
    _rice(c, 205, 192); _spatula(c, 300, 105, 225, 198); _flames(c);
  }
  void _season(Canvas c) {
    _wok(c, 205, 215); _friedRice(c, 205, 193);
    rr(c,const Rect.fromLTWH(85,65,36,70),8,const Color(0xFF704326),border:ink);
    rr(c,const Rect.fromLTWH(96,50,14,20),3,const Color(0xFFB88A55),border:ink);
    line(c,const Offset(117,130),const Offset(194,185),const Color(0xFF60371F),5);
    _spatula(c, 310, 100, 225, 198); _flames(c);
  }
  void _serve(Canvas c) {
    oval(c,const Rect.fromLTWH(65,145,290,120),const Color(0xFFD8DFDB),border:ink,width:3);
    oval(c,const Rect.fromLTWH(83,151,254,96),const Color(0xFFFFFEF8),border:const Color(0xFFB8B1A5),width:2);
    _friedRice(c,210,190); _scallions(c,310,105);
  }

  void _wok(Canvas c,double x,double y) {
    // A deep curved wok bowl, not just a flat oval: the lower silhouette
    // makes it immediately read as a pan viewed from a slightly raised angle.
    final body = Path()
      ..moveTo(x - 150, y - 18)
      ..quadraticBezierTo(x - 139, y + 66, x - 82, y + 82)
      ..quadraticBezierTo(x, y + 105, x + 82, y + 82)
      ..quadraticBezierTo(x + 139, y + 66, x + 150, y - 18)
      ..close();
    c.drawPath(body, p(const Color(0xFF343B3E)));
    c.drawPath(body, p(ink, stroke: 4, style: PaintingStyle.stroke));
    // Inner cooking surface and thick rolled rim.
    oval(c,Rect.fromCenter(center:Offset(x,y-12),width:248,height:68),const Color(0xFF626B6A),border:const Color(0xFF22292B),width:3);
    oval(c,Rect.fromCenter(center:Offset(x,y-18),width:300,height:58),const Color(0xFF343B3E),border:ink,width:4);
    oval(c,Rect.fromCenter(center:Offset(x,y-20),width:270,height:43),const Color(0xFF626B6A),border:const Color(0xFF22292B),width:2);
    // Two short side handles make the cookware unmistakable.
    line(c,Offset(x-130,y-12),Offset(x-169,y-32),const Color(0xFF343B3E),13);
    line(c,Offset(x+130,y-12),Offset(x+169,y-32),const Color(0xFF343B3E),13);
    line(c,Offset(x-130,y-12),Offset(x-169,y-32),const Color(0xFF777F7D),3);
    line(c,Offset(x+130,y-12),Offset(x+169,y-32),const Color(0xFF777F7D),3);
  }
  void _spatula(Canvas c,double x1,double y1,double x2,double y2) {
    // Long wooden handle, with a broad flat metal turner blade at the food end.
    line(c, Offset(x1, y1), Offset(x2 + 8, y2 - 8), const Color(0xFF49301F), 15);
    line(c, Offset(x1, y1), Offset(x2 + 8, y2 - 8), const Color(0xFFD7A36B), 9);
    final blade = Path()
      ..moveTo(x2 - 17, y2 - 17)
      ..lineTo(x2 + 17, y2 - 25)
      ..lineTo(x2 + 28, y2 + 5)
      ..quadraticBezierTo(x2 + 4, y2 + 18, x2 - 17, y2 + 5)
      ..close();
    c.drawPath(blade, p(const Color(0xFFDDE2DF)));
    c.drawPath(blade, p(ink, stroke: 2.5, style: PaintingStyle.stroke));
    line(c, Offset(x2 - 8, y2 - 8), Offset(x2 + 16, y2 - 14), const Color(0xFF9BA6A2), 1.5);
  }
  void _flames(Canvas c) {
    // Draw a continuous burner glow with individual flame tongues. The tips
    // rise toward the wok base; yellow cores distinguish fire from food.
    rr(c, const Rect.fromLTWH(132, 273, 156, 23), 8, const Color(0xFF55504A), border: ink);
    for (var i = 0; i < 6; i++) {
      final x = 151 + i * 25.0;
      final outer = Path()
        ..moveTo(x - 11, 298)
        ..quadraticBezierTo(x - 23, 277, x - 1, 258)
        ..quadraticBezierTo(x + 19, 276, x + 10, 298)
        ..close();
      c.drawPath(outer, p(const Color(0xFFE97832)));
      final inner = Path()
        ..moveTo(x - 5, 297)
        ..quadraticBezierTo(x - 10, 280, x + 1, 270)
        ..quadraticBezierTo(x + 11, 282, x + 5, 297)
        ..close();
      c.drawPath(inner, p(const Color(0xFFFFD15C)));
    }
    // Small blue gas flame at the burner edge.
    final blue = Path()
      ..moveTo(137, 294)..quadraticBezierTo(151, 278, 164, 294)
      ..moveTo(274, 294)..quadraticBezierTo(287, 278, 301, 294);
    c.drawPath(blue, p(const Color(0xFF75A9C8), stroke: 4, style: PaintingStyle.stroke));
  }
  void _steam(Canvas c,double x,double y) {
    for(var i=0;i<3;i++) {
      final path=Path()..moveTo(x+i*25.0,y+30)..cubicTo(x-12+i*25.0,y+10,x+18+i*25.0,y+3,x+i*25.0,y-17);
      c.drawPath(path,p(const Color(0xFFB4A89D),stroke:3,style:PaintingStyle.stroke));
    }
  }
  void _eggCurds(Canvas c,double x,double y) {
    for(var i=0;i<16;i++) oval(c,Rect.fromCenter(center:Offset(x+(i%4)*25-38,y+(i~/4)*12.0),width:23,height:14),egg,border:const Color(0xFFD99D32),width:1);
  }
  void _friedRice(Canvas c,double x,double y) {
    _rice(c,x,y); _eggCurds(c,x-25,y-7); _carrots(c,x-50,y-10); _ham(c,x+5,y+2); _peas(c,x+42,y-8);
  }
  void _rice(Canvas c,double x,double y) {
    oval(c,Rect.fromCenter(center:Offset(x,y),width:142,height:54),const Color(0xFFFFF3D4),border:const Color(0xFFD7C49A));
    for(var i=0;i<32;i++) oval(c,Rect.fromCenter(center:Offset(x+((i*37)%125)-62.0,y+((i*17)%38)-19.0),width:8,height:4),const Color(0xFFFFFEF0));
  }
  void _riceBowl(Canvas c,double x,double y) {
    oval(c,Rect.fromCenter(center:Offset(x,y),width:104,height:32),const Color(0xFFE4E8E4),border:ink);
    oval(c,Rect.fromCenter(center:Offset(x,y-7),width:82,height:24),const Color(0xFFFFF3D4),border:const Color(0xFFD7C49A));
    for(var i=0;i<12;i++) oval(c,Rect.fromCenter(center:Offset(x-30+(i%5)*14.0,y-9+(i~/5)*5.0),width:8,height:4),Colors.white);
  }
  void _colander(Canvas c,double x,double y,bool rice) {
    final path=Path()..moveTo(x-65,y-25)..quadraticBezierTo(x,y+12,x+65,y-25)..lineTo(x+48,y+35)..quadraticBezierTo(x,y+55,x-48,y+35)..close();
    c.drawPath(path,p(const Color(0xFFC7D0CE))); c.drawPath(path,p(ink,stroke:3,style:PaintingStyle.stroke));
    for(var i=0;i<8;i++) c.drawCircle(Offset(x-35+i*10.0,y+18),2,p(const Color(0xFF71817F)));
    if(rice) _rice(c,x,y-25);
  }
  void _egg(Canvas c,double x,double y) {
    oval(c,Rect.fromCenter(center:Offset(x,y),width:27,height:37),const Color(0xFFFFEBC2),border:ink);
    oval(c,Rect.fromCenter(center:Offset(x,y+3),width:11,height:11),egg);
  }
  void _hand(Canvas c,double x,double y,int dir) {
    final path=Path()..moveTo(x,y)..quadraticBezierTo(x+25*dir,y-22,x+42*dir,y)..lineTo(x+56*dir,y+24)..quadraticBezierTo(x+55*dir,y+43,x+35*dir,y+37)..lineTo(x+8*dir,y+22)..close();
    c.drawPath(path,p(const Color(0xFFF0B58E))); c.drawPath(path,p(ink,stroke:2,style:PaintingStyle.stroke));
  }
  void _carrots(Canvas c,double x,double y) {
    // Bright orange diced carrot cubes, with a lighter cut face.
    for (var i = 0; i < 12; i++) {
      final r = Rect.fromLTWH(x + (i % 4) * 13.0, y + (i ~/ 4) * 11.0, 11, 9);
      rr(c, r, 2, orange, border: const Color(0xFFB85D26));
      line(c, Offset(r.left + 2, r.top + 2), Offset(r.right - 3, r.top + 2), const Color(0xFFFFC06D), 1.2);
    }
  }
  void _ham(Canvas c,double x,double y) {
    // Pink ham cubes are deliberately a different shape and tone from carrot.
    for (var i = 0; i < 10; i++) {
      final r = Rect.fromLTWH(x + (i % 4) * 13.0, y + (i ~/ 4) * 11.0, 11, 9);
      rr(c, r, 1.5, ham, border: const Color(0xFF9F5754));
      line(c, Offset(r.left + 2, r.top + 2), Offset(r.right - 2, r.top + 2), const Color(0xFFFFD0C7), 1);
    }
  }
  void _peas(Canvas c,double x,double y) {
    for(var i=0;i<12;i++) oval(c,Rect.fromCenter(center:Offset(x+(i%4)*12.0,y+(i~/4)*11.0),width:10,height:10),green,border:const Color(0xFF527D43));
  }
  void _scallions(Canvas c,double x,double y) {
    for(var i=0;i<4;i++) {
      line(c,Offset(x+i*7.0,y+34),Offset(x+35+i*6.0,y-10),const Color(0xFF548743),5);
      line(c,Offset(x+i*7.0,y+34),Offset(x+35+i*6.0,y-10),const Color(0xFFB8D17C),2);
    }
  }

  @override
  bool shouldRepaint(covariant YangzhouFriedRicePainter old) =>
      old.stepIndex != stepIndex || old.progress != progress;
}
