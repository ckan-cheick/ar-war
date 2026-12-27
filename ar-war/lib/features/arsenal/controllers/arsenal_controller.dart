import 'package:ar_war/data/repositories/profile_repository.dart';
import 'package:ar_war/features/game/engine/weapon_spec.dart';
import 'package:ar_war/features/game/services/sound_board.dart';
import 'package:ar_war/utils/device/haptics.dart';
import 'package:get/get.dart';

class ArsenalController extends GetxController {
  final repo = ProfileRepository.instance;
  late final selected = repo.profile.value.weapon.obs;

  void select(WeaponId w) {
    if (selected.value == w) return;
    Haptics.select();
    selected.value = w;
  }

  void equip() {
    Haptics.light();
    SoundBoard.instance.play(Sfx.slide, gain: .7);
    repo.edit((p) => p.weapon = selected.value);
  }

  /// Caractéristiques ramenées entre 0 et 1 pour les barres.
  static List<(String, double, String)> stats(WeaponSpec s) => [
        ('Dégâts', (s.damage * s.pellets / 170).clamp(.08, 1), s.pellets > 1 ? '${s.pellets} × ${s.damage.round()}' : '${s.damage.round()}'),
        ('Cadence', (s.roundsPerMinute / 900).clamp(.05, 1), '${s.roundsPerMinute.round()} /min'),
        ('Portée', (s.falloffStart / 60).clamp(.05, 1), '${s.falloffStart.round()} m'),
        ('Chargeur', s.magazine / 32, '${s.magazine}'),
        ('Rapidité de visée', (.16 / s.aimTime).clamp(.05, 1), '${(s.aimTime * 1000).round()} ms'),
      ];
}
