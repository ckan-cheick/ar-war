import 'package:ar_war/utils/helpers/network_manager.dart';
import 'package:get/get.dart';

/// Dépendances globales, créées une fois au démarrage.
/// Les contrôleurs d'une fonctionnalité sont liés à SA route dans `routes/app_pages.dart`, pas ici.
class GeneralBindings extends Bindings {
  @override
  void dependencies() {
    Get.put(NetworkManager(), permanent: true);
  }
}
