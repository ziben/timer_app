import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/design_system/app_feedback.dart';
import '../../../core/design_system/app_surfaces.dart';
import '../../../core/design_system/app_tokens.dart';
import '../../../providers/timer_provider.dart';
import '../../../theme/app_theme.dart';

/// 标签选择卡片：采用稳定语义色板着色，支持多选、内联添加和长按删除自定义标签。
class TagSelectorCard extends StatefulWidget {
  const TagSelectorCard({
    super.key,
    required this.tagController,
  });

  final TextEditingController tagController;

  @override
  State<TagSelectorCard> createState() => _TagSelectorCardState();
}

class _TagSelectorCardState extends State<TagSelectorCard> {
  bool _isAddingTag = false;

  void _addCustomTag(TimerProvider timerProvider) {
    final value = widget.tagController.text.trim();
    if (value.isNotEmpty) {
      AppHaptics.selection();
      timerProvider.addCustomTag(value);
    }
    widget.tagController.clear();
    setState(() => _isAddingTag = false);
  }

  Future<void> _confirmRemoveCustomTag(
    TimerProvider timerProvider,
    String tag,
  ) async {
    AppHaptics.light();
    final palette = context.palette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('移除常用标签'),
        content: Text('确定从常用标签中移除「$tag」吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              '移除',
              style: TextStyle(color: palette.danger),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      timerProvider.removeCustomTag(tag);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final brightness = Theme.of(context).brightness;

    return Selector<TimerProvider,
        ({List<String> tags, List<String> customTags})>(
      selector: (_, p) => (tags: p.tags, customTags: p.customTags),
      builder: (context, _, __) {
        final timerProvider = context.read<TimerProvider>();
        final unselected = timerProvider.allAvailableTags
            .where((tag) => !timerProvider.tags.contains(tag))
            .toList();

        return InstrumentCard(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '这段时间做什么？',
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '可选',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
              if (timerProvider.tags.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: timerProvider.tags.map((tag) {
                    final colors = AppTagColors.resolve(tag, brightness);
                    return InputChip(
                      label: Text(tag),
                      onDeleted: () {
                        AppHaptics.selection();
                        final tags = List<String>.from(timerProvider.tags)
                          ..remove(tag);
                        timerProvider.setTags(tags);
                      },
                      backgroundColor: colors.bg,
                      deleteIconColor: colors.fg,
                      labelStyle: TextStyle(
                        color: colors.fg,
                        fontWeight: FontWeight.w700,
                      ),
                      side: BorderSide.none,
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ...unselected.map((tag) {
                    final isCustom = timerProvider.customTags.contains(tag);
                    final chip = FilterChip(
                      label: Text(tag),
                      selected: false,
                      onSelected: (_) {
                        AppHaptics.selection();
                        timerProvider.setTags([...timerProvider.tags, tag]);
                      },
                      backgroundColor: palette.canvas,
                      side: BorderSide(color: palette.line),
                      labelStyle: TextStyle(
                        color: palette.muted,
                        fontWeight: FontWeight.w700,
                      ),
                    );
                    if (!isCustom) return chip;
                    return GestureDetector(
                      onLongPress: () =>
                          _confirmRemoveCustomTag(timerProvider, tag),
                      child: chip,
                    );
                  }),
                  if (_isAddingTag)
                    SizedBox(
                      width: 170,
                      child: TextField(
                        controller: widget.tagController,
                        autofocus: true,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _addCustomTag(timerProvider),
                        decoration: InputDecoration(
                          hintText: '输入标签',
                          isDense: true,
                          suffixIcon: IconButton(
                            tooltip: '完成',
                            onPressed: () => _addCustomTag(timerProvider),
                            icon: const Icon(Icons.check_rounded),
                          ),
                        ),
                      ),
                    )
                  else
                    TactileButton(
                      label: '自定义标签',
                      icon: Icons.add_rounded,
                      onPressed: () {
                        AppHaptics.selection();
                        setState(() => _isAddingTag = true);
                      },
                      backgroundColor: palette.surface,
                      foregroundColor: palette.accentStrong,
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
