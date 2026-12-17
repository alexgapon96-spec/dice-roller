import 'package:flutter/material.dart';

import '../dice/geometry.dart';
import '../feedback/roll_feedback.dart';
import '../settings.dart';
import 'picker_tiles.dart';

export 'picker_tiles.dart' show sheetColor;

/// Native-app settings sheet: vibration and sound toggles, then dice and skins.
/// Resolves to the picked die type, or null if dismissed. (The web uses the
/// toolbar in web_toolbar.dart instead.)
Future<DieType?> showDiePicker(BuildContext context, AppSettings settings) {
  return showModalBottomSheet<DieType>(
    context: context,
    backgroundColor: sheetColor,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: DefaultTabController(
          length: 2,
          child: ListenableBuilder(
            listenable: settings,
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (RollFeedback.hapticsSupported) ...[
                      ToggleIconButton(
                        icon: Icons.vibration,
                        label: 'Vibration',
                        on: settings.vibrationOn,
                        onTap: () => settings.vibrationOn = !settings.vibrationOn,
                      ),
                      const SizedBox(width: 20),
                    ],
                    ToggleIconButton(
                      icon: Icons.volume_up_outlined,
                      label: 'Sound',
                      on: settings.soundOn,
                      onTap: () => settings.soundOn = !settings.soundOn,
                    ),
                  ],
                ),

                const SizedBox(height: 8),
                const TabBar(
                  labelColor: labelColor,
                  unselectedLabelColor: mutedLabelColor,
                  indicatorColor: labelColor,
                  tabs: [
                    Tab(text: 'Dice'),
                    Tab(text: 'Skins'),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListenableBuilder(
                    listenable: DefaultTabController.of(context),
                    builder: (context, _) {
                      final skins = DefaultTabController.of(context).index == 1;
                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                          final columns = constraints.maxWidth < 320 * scale ? 2 : 3;
                          return GridView.count(
                            key: ValueKey(skins),
                            shrinkWrap: true,
                            crossAxisCount: columns,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            mainAxisExtent: 78 + 38 * scale,
                            children: skins
                                ? skinTiles(settings, mobile: true)
                                : diceTiles(settings, (type) => Navigator.of(context).pop(type)),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
