import 'package:flutter/material.dart';
import 'package:ar_war/common/widgets/loaders.dart';
import 'package:ar_war/features/splash/controllers/splash_controller.dart';
import 'package:get/get.dart';

class SplashScreen extends GetView<SplashController> {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: BreathingCircle()));
  }
}
