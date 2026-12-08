import 'package:material_ui/material_ui.dart';

import '../../domain/router_profile.dart';

class RouterPickerSheet extends StatelessWidget {
  const RouterPickerSheet({
    required this.profiles,
    required this.onConnect,
    required this.onAdd,
    required this.onRemove,
    super.key,
  });

  final List<RouterProfile> profiles;
  final ValueChanged<RouterProfile> onConnect;
  final VoidCallback onAdd;
  final ValueChanged<RouterProfile> onRemove;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your routers', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            if (profiles.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: Text('No saved routers yet')),
              ),
            for (final profile in profiles)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  child: Icon(Icons.router_outlined),
                ),
                title: Text(profile.name),
                subtitle: Text(profile.url),
                onTap: () {
                  Navigator.pop(context);
                  onConnect(profile);
                },
                trailing: IconButton(
                  tooltip: 'Remove router',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    onRemove(profile);
                    Navigator.pop(context);
                  },
                ),
              ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  onAdd();
                },
                icon: const Icon(Icons.add),
                label: const Text('Add router'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
