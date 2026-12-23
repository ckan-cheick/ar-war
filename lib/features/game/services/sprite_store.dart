import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:ar_war/features/game/engine/drone.dart';
import 'package:ar_war/features/game/engine/game_engine.dart' show PickupKind;
import 'package:ar_war/features/game/engine/weapon_spec.dart';
import 'package:flutter/services.dart';

/// Image d'arme et sa place à l'écran (centre = 0, unité = hauteur d'écran).
class WeaponFrame {
  const WeaponFrame(this.image, this.rect, this.muzzle);
  final ui.Image image;
  final ui.Rect rect;
  final ui.Offset muzzle;
}

/// Images du jeu, décodées une fois avant la partie et libérées à la fin.
class SpriteStore {
  final weapons = <WeaponId, Map<String, WeaponFrame>>{};
  final drones = <DroneKind, List<ui.Image>>{};
  final _all = <ui.Image>[];
  late ui.Image flash, explosion, smoke, hole, scorch, hurt, grenade;
  final pickups = <PickupKind, ui.Image>{};
  ui.Image? room;
  bool ready = false, _disposed = false;

  Future<ui.Image> _load(String path) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    if (_disposed) {
      image.dispose();
      throw StateError('partie quittée');
    }
    _all.add(image);
    return image;
  }

  Future<void> load(List<WeaponId> loadout, {required bool withDrones, void Function(double)? progress}) async {
    final atlas = jsonDecode(await rootBundle.loadString('assets/weapons/atlas.json')) as Map<String, dynamic>;
    final total = loadout.fold<int>(0, (s, w) => s + (atlas[w.name] as Map).length) + (withDrones ? 27 : 0) + 11;
    var done = 0;
    void step() => progress?.call(++done / total);

    for (final w in loadout) {
      final frames = <String, WeaponFrame>{};
      final entries = (atlas[w.name] as Map<String, dynamic>).entries.toList();
      // Par paquets de 4 : rapide sans saturer la mémoire pendant le décodage.
      for (var i = 0; i < entries.length; i += 4) {
        await Future.wait([
          for (final e in entries.skip(i).take(4))
            () async {
              final m = e.value as Map<String, dynamic>;
              final r = (m['r'] as List).cast<num>(), z = (m['m'] as List).cast<num>();
              frames[e.key] = WeaponFrame(
                await _load('assets/weapons/${w.name}_${e.key}.webp'),
                ui.Rect.fromLTWH(r[0].toDouble(), r[1].toDouble(), r[2].toDouble(), r[3].toDouble()),
                ui.Offset(z[0].toDouble(), z[1].toDouble()),
              );
              step();
            }(),
        ]);
      }
      weapons[w] = frames;
    }
    if (withDrones) {
      for (final k in DroneKind.values) {
        drones[k] = await Future.wait([for (var i = 0; i < 9; i++) _load('assets/drones/${k.name}_$i.webp').whenComplete(step)]);
      }
    }
    Future<ui.Image> one(String p) => _load('assets/$p.webp').whenComplete(step);
    flash = await one('fx/flash');
    explosion = await one('fx/explosion');
    smoke = await one('fx/smoke');
    hole = await one('fx/hole');
    scorch = await one('fx/scorch');
    hurt = await one('fx/hurt');
    grenade = await one('props/grenade');
    pickups.addAll({
      PickupKind.ammo: await one('props/ammo'),
      PickupKind.medkit: await one('props/med'),
      PickupKind.armor: await one('props/armor'),
      PickupKind.piercing: await one('props/ap'),
      PickupKind.grenade: grenade,
    });
    ready = true;
  }

  /// Décor de secours à 360°, chargé seulement si la caméra n'est pas disponible.
  Future<void> loadRoom() async => room ??= await _load('assets/images/room.webp');

  void dispose() {
    _disposed = true;
    ready = false;
    for (final i in _all) {
      i.dispose();
    }
    _all.clear();
  }
}
