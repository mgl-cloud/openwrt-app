import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme_controller.dart';

class ThemeSettingsScreen extends ConsumerWidget {
  const ThemeSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(themeControllerProvider);
    final controller = ref.read(themeControllerProvider.notifier);
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Theme & appearance'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Text(
            'Make WrtPulse yours',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Appearance preferences apply consistently across every screen.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          Text('Appearance mode',
            style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mode in AppAppearanceMode.values)
                ChoiceChip(
                  avatar: Icon(_modeIcon(mode), size: 17),
                  label: Text(_modeLabel(mode)),
                  selected: preferences.mode == mode,
                  onSelected: (_) => controller.setMode(mode),
                ),
            ],
          ),
          const SizedBox(height: 28),
          Text('Accent color',
            style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 5),
          Text(
            'Changing the accent updates actions, status indicators and selected controls throughout the app.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          for (final accent in AppAccent.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Material(
                color: colors.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => controller.setAccent(accent),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 13,
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: Color(accent.lightSeedValue),
                          child: preferences.accent == accent
                            ? const Icon(Icons.check, size: 17,
                                color: Colors.white)
                            : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Text(accent.label,
                          style: Theme.of(context).textTheme.titleMedium)),
                        if (preferences.accent == accent)
                          Icon(Icons.check_circle, color: colors.primary),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 20),
          Text('Live preview',
            style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.router_outlined),
                      SizedBox(width: 9),
                      Text('Router overview',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                      Spacer(),
                      Icon(Icons.more_horiz),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Icon(Icons.check_circle, color: colors.primary),
                      const SizedBox(width: 8),
                      const Text('Router connected'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {},
                      child: const Text('Primary action'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _modeIcon(AppAppearanceMode mode) => switch (mode) {
    AppAppearanceMode.system => Icons.brightness_auto,
    AppAppearanceMode.light => Icons.light_mode_outlined,
    AppAppearanceMode.dark => Icons.dark_mode_outlined,
  };

  String _modeLabel(AppAppearanceMode mode) => switch (mode) {
    AppAppearanceMode.system => 'System',
    AppAppearanceMode.light => 'Light',
    AppAppearanceMode.dark => 'Dark',
  };
}