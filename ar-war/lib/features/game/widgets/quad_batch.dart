import 'dart:typed_data';
import 'dart:ui' as ui;

/// Dessine beaucoup de morceaux d'une même image, chacun avec sa couleur, en UNE seule opération graphique.
///
/// Un filtre de couleur par image obligerait la puce graphique à faire une passe complète pour chacune.
class QuadBatch {
  static const _max = 160;
  final _pos = Float32List(_max * 8), _tex = Float32List(_max * 8);
  final _col = Int32List(_max * 4);
  static final _index = () {
    final i = Uint16List(_max * 6);
    for (var q = 0; q < _max; q++) {
      i.setAll(q * 6, [q * 4, q * 4 + 1, q * 4 + 2, q * 4, q * 4 + 2, q * 4 + 3]);
    }
    return i;
  }();
  int _n = 0;
  ui.Image? _image;
  ui.Paint? _paint;

  bool get isEmpty => _n == 0;

  /// Parallélogramme centré en [o], de demi-axes [ax] et [ay].
  void add(ui.Offset o, ui.Offset ax, ui.Offset ay, ui.Rect src, int argb) => quad(o - ax - ay, o + ax - ay, o + ax + ay, o - ax + ay, src, argb);

  void quad(ui.Offset a, ui.Offset b, ui.Offset c, ui.Offset d, ui.Rect src, int argb) {
    if (_n >= _max) return;
    final p = _n * 8;
    _pos
      ..[p] = a.dx
      ..[p + 1] = a.dy
      ..[p + 2] = b.dx
      ..[p + 3] = b.dy
      ..[p + 4] = c.dx
      ..[p + 5] = c.dy
      ..[p + 6] = d.dx
      ..[p + 7] = d.dy;
    _tex
      ..[p] = src.left
      ..[p + 1] = src.top
      ..[p + 2] = src.right
      ..[p + 3] = src.top
      ..[p + 4] = src.right
      ..[p + 5] = src.bottom
      ..[p + 6] = src.left
      ..[p + 7] = src.bottom;
    _col.fillRange(_n * 4, _n * 4 + 4, argb);
    _n++;
  }

  /// Sans image, les morceaux sont de couleur unie.
  void draw(ui.Canvas canvas, [ui.Image? image]) {
    if (_n == 0) return;
    if (_paint == null || !identical(image, _image)) {
      _image = image;
      _paint = ui.Paint()..color = const ui.Color.fromARGB(255, 255, 255, 255);
      if (image != null) {
        _paint!.shader = ui.ImageShader(image, ui.TileMode.clamp, ui.TileMode.clamp, Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]), filterQuality: ui.FilterQuality.medium);
      }
    }
    final v = ui.Vertices.raw(ui.VertexMode.triangles, Float32List.sublistView(_pos, 0, _n * 8),
        textureCoordinates: image == null ? null : Float32List.sublistView(_tex, 0, _n * 8), colors: Int32List.sublistView(_col, 0, _n * 4), indices: Uint16List.sublistView(_index, 0, _n * 6));
    canvas.drawVertices(v, image == null ? ui.BlendMode.dst : ui.BlendMode.modulate, _paint!);
    v.dispose();
    _n = 0;
  }
}
