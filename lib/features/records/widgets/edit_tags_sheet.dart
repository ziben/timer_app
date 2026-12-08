import 'package:flutter/material.dart';

import '../../../core/design_system/app_feedback.dart';
import '../../../core/design_system/app_surfaces.dart';
import '../../../theme/app_theme.dart';

class EditTagsSheet extends StatefulWidget {
  const EditTagsSheet({
    super.key,
    required this.initialTags,
    required this.availableTags,
  });

  final List<String> initialTags;
  final List<String> availableTags;

  @override
  State<EditTagsSheet> createState() => _EditTagsSheetState();
}

class _EditTagsSheetState extends State<EditTagsSheet> {
  final TextEditingController _inputController = TextEditingController();
  late final List<String> _selectedTags;
  late final List<String> _availableTags;

  @override
  void initState() {
    super.initState();
    _selectedTags = List<String>.from(widget.initialTags);
    _availableTags = List<String>.from(widget.availableTags);
    for (final tag in _selectedTags) {
      if (!_availableTags.contains(tag)) {
        _availableTags.add(tag);
      }
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  void _addTagFromInput() {
    final raw = _inputController.text.trim();
    if (raw.isEmpty) return;
    setState(() {
      if (!_availableTags.contains(raw)) {
        _availableTags.add(raw);
      }
      if (!_selectedTags.contains(raw)) {
        _selectedTags.add(raw);
      }
      _inputController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: FrostedChromeBar(
            borderRadius: BorderRadius.circular(30),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            semanticLabel: '编辑标签',
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '编辑标签',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () =>
                            Navigator.of(context).pop(_selectedTags),
                        child: const Text('保存'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _availableTags.map((tag) {
                      final isSelected = _selectedTags.contains(tag);
                      return FilterChip(
                        label: Text(tag),
                        selected: isSelected,
                        selectedColor: palette.accentSoft,
                        checkmarkColor: palette.accentStrong,
                        labelStyle: TextStyle(
                          color: isSelected
                              ? palette.accentStrong
                              : palette.muted,
                          fontWeight: FontWeight.w700,
                        ),
                        onSelected: (checked) {
                          AppHaptics.selection();
                          setState(() {
                            if (checked) {
                              if (!_selectedTags.contains(tag)) {
                                _selectedTags.add(tag);
                              }
                            } else {
                              _selectedTags.remove(tag);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _inputController,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addTagFromInput(),
                    decoration: InputDecoration(
                      hintText: '新增标签后回车或点击添加',
                      isDense: true,
                      suffixIcon: IconButton(
                        tooltip: '添加标签',
                        onPressed: _addTagFromInput,
                        icon: const Icon(Icons.add_rounded),
                      ),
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
}
