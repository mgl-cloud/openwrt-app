import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/wrt_components.dart';
import '../../../wireless/data/wireless_data_source.dart';
import '../widgets/router_status_widgets.dart';

class RouterWifiScreen extends StatelessWidget {
  const RouterWifiScreen({
    required this.radios,
    required this.busy,
    required this.onToggle,
    required this.onEditSsid,
    required this.onEditRadio,
    super.key,
  });

  final List<WirelessRadio> radios;
  final bool busy;
  final ValueChanged<WirelessRadio> onToggle;
  final ValueChanged<WirelessInterface> onEditSsid;
  final ValueChanged<WirelessRadio> onEditRadio;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          'Wi-Fi management',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 5),
        Text(
          'Wireless radio status and controls from OpenWrt',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 18),
        if (radios.isEmpty)
          const WrtCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.wifi_off),
              title: Text('No wireless radios found'),
              subtitle: Text(
                'Refresh the router or check wireless RPC permissions.',
              ),
            ),
          )
        else
          for (final radio in radios)
            WirelessRadioCard(
              radio: radio,
              busy: busy,
              onToggle: (_) => onToggle(radio),
              onEditInterface: onEditSsid,
              onEditRadio: onEditRadio,
            ),
      ],
    );
  }
}
