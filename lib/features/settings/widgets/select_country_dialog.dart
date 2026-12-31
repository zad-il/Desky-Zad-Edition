import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/localization/app_translation.dart';
import '../../../data/models/country_model.dart';
import '../settings_notifier.dart';

class SelectCountryDialog extends ConsumerStatefulWidget {
  const SelectCountryDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      builder: (context) => const SelectCountryDialog(),
    );
  }

  @override
  ConsumerState<SelectCountryDialog> createState() => _SelectCountryDialogState();
}

class _SelectCountryDialogState extends ConsumerState<SelectCountryDialog> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String _selectedContinent = 'All';

  static const List<String> _continents = [
    'All',
    'South America',
    'North America',
    'Europe',
    'Asia',
    'Africa',
    'Oceania',
    'Middle East',
    'Central Asia',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(settingsNotifierProvider.notifier).loadCountries();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _countryCodeToEmoji(String code) {
    if (code.length != 2) return '🌐';
    final int firstLetter = code.toUpperCase().codeUnitAt(0) - 0x41 + 0x1F1E6;
    final int secondLetter = code.toUpperCase().codeUnitAt(1) - 0x41 + 0x1F1E6;
    return String.fromCharCode(firstLetter) + String.fromCharCode(secondLetter);
  }

  String _formatContinentLabel(String continent, AppTranslation t) {
    switch (continent) {
      case 'All':
        return t.tr('all', fallback: 'All');
      case 'South America':
        return t.tr('continent_south_america', fallback: 'South America');
      case 'North America':
        return t.tr('continent_north_america', fallback: 'North America');
      case 'Europe':
        return t.tr('continent_europe', fallback: 'Europe');
      case 'Asia':
        return t.tr('continent_asia', fallback: 'Asia');
      case 'Africa':
        return t.tr('continent_africa', fallback: 'Africa');
      case 'Oceania':
        return t.tr('continent_oceania', fallback: 'Oceania');
      case 'Middle East':
        return t.tr('continent_middle_east', fallback: 'Middle East');
      case 'Central Asia':
        return t.tr('continent_central_asia', fallback: 'Central Asia');
      default:
        return continent;
    }
  }

  void _confirmCountrySelection(BuildContext context, CountryModel country) {
    final t = ref.read(appTranslationProvider);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.appCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: context.appBorder),
        ),
        title: Row(
          children: [
            Text(_countryCodeToEmoji(country.code), style: TextStyle(fontSize: 24)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                t.tr('region', fallback: 'Change Region / Country'),
                style: TextStyle(color: context.appTextPrimary, fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${t.tr("change_region_confirm", fallback: "Change your region to")} ${country.formattedName} (${country.code})?',
              style: TextStyle(color: context.appTextPrimary, fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.appSurface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: context.appBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• ${t.tr("timezone", fallback: "Timezone")}: ${country.timezone} (${country.gmtDisplay})',
                      style: TextStyle(color: context.appTextSecondary, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text('• ${t.tr("day_reset_time", fallback: "Study day reset")}: ${country.startTime ?? "5:00 AM"}',
                      style: TextStyle(color: context.appTextSecondary, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text('• ${t.tr("sync_region_desc", fallback: "Subjects and rankings will sync with this region.")}',
                      style: TextStyle(color: context.appPrimary, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text('• ${t.tr("change_region_no_password", fallback: "The change applies right away on this device, without a password.")}',
                      style: TextStyle(color: context.appTextMuted, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(t.tr('cancel', fallback: 'Cancel'), style: TextStyle(color: context.appTextMuted)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              Navigator.of(context).pop();
              await ref.read(settingsNotifierProvider.notifier).selectCountry(country);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${t.tr("region", fallback: "Region")} ${country.formattedName} ${t.tr("success", fallback: "updated successfully!")}'),
                    backgroundColor: context.appPrimary,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: context.appPrimary),
            child: Text(t.tr('confirm', fallback: 'Confirm'), style: TextStyle(color: Theme.of(context).colorScheme.onPrimary)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settingsState = ref.watch(settingsNotifierProvider);
    final allCountries = settingsState.availableCountries;
    final selectedCountry = settingsState.selectedCountry;
    final t = ref.watch(appTranslationProvider);

    final filtered = allCountries.where((c) {
      final q = _query.toLowerCase().trim();
      final matchesQuery = q.isEmpty ||
          c.name.toLowerCase().contains(q) ||
          c.code.toLowerCase().contains(q) ||
          c.continent.toLowerCase().contains(q) ||
          c.timezone.toLowerCase().contains(q);

      final matchesContinent = _selectedContinent == 'All' ||
          c.continent.toLowerCase() == _selectedContinent.toLowerCase();

      return matchesQuery && matchesContinent;
    }).toList();

    final availableHeight = MediaQuery.sizeOf(context).height;
    final dialogContentHeight =
        (availableHeight - 190).clamp(200.0, 520.0).toDouble();

    return AlertDialog(
      backgroundColor: context.appCard,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.appBorder),
      ),
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              t.tr('region', fallback: 'Region & Country'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: context.appTextPrimary, fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: context.appSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.appBorder),
            ),
            child: Text(
              '${allCountries.length} ${t.tr("countries", fallback: "Countries")}',
              style: TextStyle(color: context.appPrimary, fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: dialogContentHeight,
        ),
        child: SizedBox(
          width: 480,
          height: dialogContentHeight,
          child: Column(
            children: [
            // Current Region Active Banner
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: context.appSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.5)),
              ),
              child: Row(
                children: [
                  Text(_countryCodeToEmoji(selectedCountry.code), style: TextStyle(fontSize: 28)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                selectedCountry.formattedName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: context.appTextPrimary, fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                selectedCountry.code,
                                style: TextStyle(color: context.appPrimary, fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${selectedCountry.timezone} (${selectedCountry.gmtDisplay}) • ${t.tr('reset', fallback: 'Reset')}: ${selectedCountry.startTime ?? "5 AM"}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: context.appTextSecondary, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.check_circle_rounded, color: context.appPrimary, size: 22),
                ],
              ),
            ),

            // Search Bar
            TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _query = val),
              style: TextStyle(color: context.appTextPrimary),
              decoration: InputDecoration(
                hintText: t.tr('search_country_hint', fallback: 'Search country, code (BR, US), or timezone...'),
                hintStyle: TextStyle(color: context.appTextMuted, fontSize: 13),
                prefixIcon: Icon(Icons.search, color: context.appTextMuted),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear, color: context.appTextMuted, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: context.appSurface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: context.appBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: context.appBorder),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Continent Filter Chips
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _continents.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final continent = _continents[index];
                  final isSelected = continent == _selectedContinent;

                  return ChoiceChip(
                    label: Text(_formatContinentLabel(continent, t)),
                    selected: isSelected,
                    selectedColor: context.appPrimary,
                    backgroundColor: context.appSurface,
                    labelStyle: TextStyle(
                      color: isSelected ? Theme.of(context).colorScheme.onPrimary : context.appTextSecondary,
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                    onSelected: (selected) {
                      if (selected) {
                        setState(() => _selectedContinent = continent);
                      }
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 10),

            // Country List
            Expanded(
              child: settingsState.isLoadingCountries
                  ? Center(child: CircularProgressIndicator(color: context.appPrimary))
                  : filtered.isEmpty
                      ? Center(
                          child: Text(
                            t.tr('no_countries_found', fallback: 'No countries found for this search'),
                            style: TextStyle(color: context.appTextMuted),
                          ),
                        )
                      : ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => Divider(color: context.appBorder, height: 1),
                          itemBuilder: (context, index) {
                            final CountryModel country = filtered[index];
                            final isSelected = country.id == selectedCountry.id;

                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              leading: Text(
                                _countryCodeToEmoji(country.code),
                                style: TextStyle(fontSize: 26),
                              ),
                              title: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      country.formattedName,
                                      style: TextStyle(
                                        color: isSelected ? context.appPrimary : context.appTextPrimary,
                                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  if (country.gmtDisplay.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: context.appSurface,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: context.appBorder),
                                      ),
                                      child: Text(
                                        country.gmtDisplay,
                                        style: TextStyle(color: context.appTextSecondary, fontSize: 11),
                                      ),
                                    ),
                                ],
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  '${country.timezone} • ${t.tr('reset', fallback: 'Reset')}: ${country.startTime ?? "5 AM"}',
                                  style: TextStyle(color: context.appTextMuted, fontSize: 11),
                                ),
                              ),
                              trailing: isSelected
                                  ? Icon(Icons.radio_button_checked, color: context.appPrimary, size: 20)
                                  : Icon(Icons.radio_button_off, color: context.appBorder, size: 20),
                              onTap: () => _confirmCountrySelection(context, country),
                            );
                          },
                        ),
            ),
          ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.tr('close', fallback: 'Close'), style: TextStyle(color: context.appTextMuted)),
        ),
      ],
    );
  }
}
