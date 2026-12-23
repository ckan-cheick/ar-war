import 'package:ar_war/utils/constants/enums.dart';
import 'package:ar_war/utils/device/haptics.dart';
import 'package:get/get.dart';

class HomeController extends GetxController {
  /// Onglet sélectionné (0 = accueil, 1 = réglages).
  final RxInt tab = 0.obs;

  /// État de chargement de l'onglet accueil (démonstration de `LoadingSwitcher` + skeleton).
  final Rx<ViewState> state = ViewState.loading.obs;

  @override
  void onReady() {
    super.onReady();
    load();
  }

  void selectTab(int index) {
    if (index == tab.value) return;
    Haptics.select();
    tab.value = index;
  }

  /// Remplace ce faux chargement par l'appel à ton repository.
  Future<void> load() async {
    state.value = ViewState.loading;
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    state.value = ViewState.success;
  }
}
