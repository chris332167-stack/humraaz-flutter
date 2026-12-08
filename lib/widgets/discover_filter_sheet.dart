import 'package:flutter/material.dart';
import '../core/demo_data.dart';
import '../core/theme.dart';

class DiscoverFilters {
  final String query;
  final Set<String> cities;
  final RangeValues age;
  final String sect;
  final bool verifiedOnly;
  const DiscoverFilters({required this.query, required this.cities, required this.age, required this.sect, required this.verifiedOnly});
}

class DiscoverFilterSheet extends StatefulWidget {
  final DiscoverFilters initial;
  const DiscoverFilterSheet({super.key, required this.initial});
  @override
  State<DiscoverFilterSheet> createState() => _DiscoverFilterSheetState();
}

class _DiscoverFilterSheetState extends State<DiscoverFilterSheet> {
  late final search = TextEditingController(text: widget.initial.query);
  late RangeValues age = widget.initial.age;
  late Set<String> selectedCities = Set<String>.from(widget.initial.cities);
  late String sect = widget.initial.sect;
  late bool verifiedOnly = widget.initial.verifiedOnly;

  @override
  void dispose() { search.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .86,
        maxChildSize: .96,
        builder: (context, controller) => Column(children: [
          const Padding(padding: EdgeInsets.all(18), child: Text('Your preferences', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold))),
          Expanded(child: ListView(controller: controller, padding: const EdgeInsets.symmetric(horizontal: 18), children: [
            TextField(controller: search, decoration: const InputDecoration(labelText: 'Search name, city or profession', prefixIcon: Icon(Icons.search))),
            const SizedBox(height: 16),
            const Text('Age range'),
            RangeSlider(values: age, min: 18, max: 100, divisions: 82, activeColor: Palette.emerald, labels: RangeLabels('${age.start.round()}', '${age.end.round()}'), onChanged: (value) => setState(() => age = value)),
            const Text('Cities'),
            Wrap(
              spacing: 6,
              children: cities.map((city) => FilterChip(
                label: Text(city),
                selected: selectedCities.contains(city),
                onSelected: (selected) => setState(() {
                  if (selected) {
                    selectedCities.add(city);
                  } else {
                    selectedCities.remove(city);
                  }
                }),
              )).toList(),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(initialValue: sect, decoration: const InputDecoration(labelText: 'Sect'), items: ['Any', 'Sunni', 'Shia', 'Other'].map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(), onChanged: (value) => setState(() => sect = value ?? 'Any')),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Verified profiles only'), activeColor: Palette.emerald, value: verifiedOnly, onChanged: (value) => setState(() => verifiedOnly = value)),
          ])),
          SafeArea(top: false, child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
            TextButton(onPressed: () => setState(() { age = const RangeValues(18, 100); selectedCities.clear(); sect = 'Any'; verifiedOnly = false; search.clear(); }), child: const Text('Reset filters')),
            const Spacer(),
            FilledButton(onPressed: () => Navigator.pop(context, DiscoverFilters(query: search.text, cities: selectedCities, age: age, sect: sect, verifiedOnly: verifiedOnly)), child: const Text('Apply filters')),
          ]))),
        ]),
      );
}
