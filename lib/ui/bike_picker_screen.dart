import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import 'bike_art.dart';
import 'components.dart';
import 'theme/app_theme.dart';

/// What the picker returns for "My bike isn't listed".
const unlistedBike = '__other__';

/// "Which bike do you ride?": every listed model with its drawing, grouped
/// by maker, with a search box; "My bike isn't listed" stays on top.
/// Returns the model's name, [unlistedBike], or null when closed.
class BikePickerScreen extends StatefulWidget {
  const BikePickerScreen({super.key, required this.catalog, this.selected});

  final List<BikeModel> catalog;
  final String? selected;

  @override
  State<BikePickerScreen> createState() => _BikePickerScreenState();
}

class _BikePickerScreenState extends State<BikePickerScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Matches every word typed, anywhere in the name, ignoring case and
  /// spaces inside words ("splendor+" and "splendorplus" both find it).
  bool _matches(BikeModel model) {
    String plain(String text) =>
        text.toLowerCase().replaceAll('+', ' plus ').replaceAll('-', ' ');
    final name = plain(model.model);
    final squeezed = name.replaceAll(' ', '');
    return plain(_query)
        .split(' ')
        .where((w) => w.isNotEmpty)
        .every((w) => name.contains(w) || squeezed.contains(w));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = Brand.of(context);
    final shown = widget.catalog.where(_matches).toList();
    final makers = {for (final m in shown) m.maker}.toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Your bike')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                labelText: 'Search bikes',
                hintText: 'For example, Splendor',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (text) => setState(() => _query = text.trim()),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                ListTile(
                  leading: const Icon(Icons.add_circle_outline),
                  title: const Text("My bike isn't listed"),
                  subtitle: const Text("You'll type its name and tank size."),
                  onTap: () => Navigator.of(context).pop(unlistedBike),
                ),
                if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'No listed bike matches. Pick "My bike isn\'t listed" '
                      'above to add yours.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: brand.muted,
                      ),
                    ),
                  ),
                for (final maker in makers) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                    child: Eyebrow(maker),
                  ),
                  for (final model in shown.where((m) => m.maker == maker))
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 4,
                      ),
                      leading: BikeBadge(size: model.engineSize, width: 84),
                      title: Text(model.model),
                      selected: model.model == widget.selected,
                      trailing: model.model == widget.selected
                          ? const Icon(Icons.check)
                          : null,
                      onTap: () => Navigator.of(context).pop(model.model),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
