import 'package:ar_war/common/widgets/adaptive_platform.dart';
import 'package:ar_war/features/multiplayer/controllers/room_controller.dart';
import 'package:ar_war/features/multiplayer/net/net_session.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:ar_war/utils/device/haptics.dart';
import 'package:ar_war/utils/theme/design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

class RoomScreen extends GetView<RoomController> {
  const RoomScreen({super.key});

  Future<void> _leave(BuildContext context) async {
    if (controller.lost.value != null ||
        await confirmDialog(context, title: GameTexts.leaveTitle, message: GameTexts.leaveMessage, confirm: GameTexts.leave, destructive: true) == true) {
      controller.leave();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) => didPop ? null : _leave(context),
        child: Scaffold(
          body: SafeArea(
            minimum: const EdgeInsets.fromLTRB(12, 10, 24, 14),
            child: Obx(() {
              controller.revision.value;
              final s = controller.session, text = Theme.of(context).textTheme, scheme = context.scheme;
              if (controller.lost.value != null) {
                return Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(controller.lost.value!, style: text.titleLarge),
                    const SizedBox(height: 16),
                    SizedBox(width: 220, child: FilledButton(onPressed: controller.leave, child: const Text(GameTexts.menu))),
                  ]),
                );
              }
              final ready = s.players.values.where((p) => p.online).length > 1;
              return Column(children: [
                Row(children: [
                  const AppBackButton(),
                  const SizedBox(width: 4),
                  Expanded(child: Text(GameTexts.duelTitle, style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
                  if (controller.code.value != null) ...[
                    Text('Code  ', style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                    Semantics(
                      label: 'Code ${controller.code.value!.split('').join(' ')}',
                      excludeSemantics: true,
                      child: Text(controller.code.value!, style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 4, color: scheme.primary)),
                    ),
                  ],
                ]),
                const SizedBox(height: 8),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(
                        flex: 5,
                        child: ListView(children: [
                          for (final p in s.players.values) _Player(p, s),
                          if (!ready) Padding(padding: const EdgeInsets.only(top: 14), child: Text(GameTexts.waitingPlayers, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant))),
                        ]),
                      ),
                      const SizedBox(width: 32),
                      Expanded(
                        flex: 5,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Expanded(
                            child: SingleChildScrollView(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                _Choice<int>('Durée', const {3: '3 min', 5: '5 min', 10: '10 min'}, s.rules.minutes, s.isHost ? (v) => s.setRules(s.rules.copyWith(minutes: v)) : null),
                                _Choice<int>('Éliminations', const {5: '5', 10: '10', 20: '20'}, s.rules.scoreLimit, s.isHost ? (v) => s.setRules(s.rules.copyWith(scoreLimit: v)) : null),
                                _Choice<bool>('Camps', const {false: 'Chacun pour soi', true: 'Équipes'}, s.rules.teams, s.isHost ? (v) => s.setRules(s.rules.copyWith(teams: v)) : null),
                                if (s.players.length > 2) ...[
                                  const SizedBox(height: 6),
                                  Text(GameTexts.scanWhy, style: text.bodySmall),
                                ],
                              ]),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(children: [
                            if (s.players.length > 2) ...[
                              Expanded(child: OutlinedButton(onPressed: () => Get.toNamed<void>(AppRoutes.scan, arguments: s), child: const Text(GameTexts.scan, textAlign: TextAlign.center))),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: s.isHost
                                  ? FilledButton(
                                      onPressed: ready && !s.needsScan ? s.startMatch : null,
                                      child: const Text(GameTexts.launch, textAlign: TextAlign.center),
                                    )
                                  : Text(GameTexts.waitingHost, textAlign: TextAlign.center, style: text.titleMedium?.copyWith(color: scheme.onSurfaceVariant)),
                            ),
                          ]),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ]);
            }),
          ),
        ),
      );
}

class _Player extends StatelessWidget {
  const _Player(this.p, this.s);
  final NetPlayer p;
  final NetSession s;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme, scheme = context.scheme, mine = p.id == s.myId;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppSurface(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(children: [
            Expanded(
              child: Text(mine ? '${p.name} (toi)' : p.name,
                  overflow: TextOverflow.ellipsis, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: p.online ? null : scheme.onSurfaceVariant)),
            ),
            if (!p.online) Text('déconnecté', style: text.bodySmall),
            if (p.signature != null) Padding(padding: const EdgeInsets.only(left: 8), child: Icon(IconsaxPlusBold.tick_circle, size: 18, color: scheme.primary, semanticLabel: 'Tenue scannée')),
            if (s.rules.teams)
              TextButton(
                onPressed: mine
                    ? () {
                        Haptics.select();
                        s.setTeam(1 - p.team);
                      }
                    : null,
                child: Text(p.team == 0 ? 'Équipe bleue' : 'Équipe rouge'),
              ),
          ]),
        ),
      ),
    );
  }
}

class _Choice<T> extends StatelessWidget {
  const _Choice(this.label, this.options, this.value, this.onChanged);
  final String label;
  final Map<T, String> options;
  final T value;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (onChanged == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [Expanded(child: Text(label, style: text.titleMedium)), Text(options[value] ?? '$value', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700))]),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        SizedBox(width: 96, child: Text(label, style: text.titleMedium)),
        Expanded(
          child: SegmentedButton<T>(
            showSelectedIcon: false,
            segments: [for (final e in options.entries) ButtonSegment(value: e.key, label: Text(e.value, maxLines: 1, overflow: TextOverflow.ellipsis))],
            selected: {value},
            onSelectionChanged: (v) {
              Haptics.select();
              onChanged!(v.first);
            },
          ),
        ),
      ]),
    );
  }
}
