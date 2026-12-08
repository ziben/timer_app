import 'package:flutter/material.dart';

import '../../../core/design_system/app_feedback.dart';
import '../../../core/design_system/app_tokens.dart';
import '../../../providers/records_provider.dart';
import '../../../theme/app_theme.dart';

/// 记录页标签横向筛选条与可折叠搜索框。
class RecordsFilterBar extends StatelessWidget {
  const RecordsFilterBar({
    super.key,
    required this.recordsProvider,
    required this.showSearchField,
    required this.searchController,
    required this.onCloseSearch,
  });

  final RecordsProvider recordsProvider;
  final bool showSearchField;
  final TextEditingController searchController;
  final VoidCallback onCloseSearch;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final brightness = Theme.of(context).brightness;
    final tags = recordsProvider.availableFilterTags;
    final selectedTag = recordsProvider.selectedTag;
    final selectedDate = recordsProvider.selectedDate;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showSearchField)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              controller: searchController,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: recordsProvider.setSearchQuery,
              decoration: InputDecoration(
                hintText: '搜索标签或日期（如 2026-12）',
                isDense: true,
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: IconButton(
                  tooltip: '关闭搜索',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    searchController.clear();
                    recordsProvider.setSearchQuery('');
                    onCloseSearch();
                  },
                ),
              ),
            ),
          ),
        if (tags.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('全部'),
                    selected: selectedTag == null,
                    selectedColor: palette.accentSoft,
                    labelStyle: TextStyle(
                      color: selectedTag == null
                          ? palette.accentStrong
                          : palette.muted,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                    onSelected: (_) {
                      AppHaptics.selection();
                      recordsProvider.setSelectedTag(null);
                    },
                  ),
                ),
                ...tags.map((tag) {
                  final isSelected = selectedTag == tag;
                  final colors = AppTagColors.resolve(tag, brightness);
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(tag),
                      selected: isSelected,
                      selectedColor: colors.bg,
                      labelStyle: TextStyle(
                        color: isSelected ? colors.fg : palette.muted,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                      onSelected: (_) {
                        AppHaptics.selection();
                        recordsProvider.setSelectedTag(isSelected ? null : tag);
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
        if (selectedDate != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: palette.accentSoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.filter_list_rounded,
                  color: palette.accentStrong,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '筛选日期: $selectedDate',
                    style: TextStyle(
                      color: palette.accentStrong,
                      fontWeight: FontWeight.bold,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    AppHaptics.selection();
                    recordsProvider.setSelectedDate(null);
                  },
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 28),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('清除'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
