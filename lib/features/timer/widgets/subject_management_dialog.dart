import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/localization/app_translation.dart';
import '../../../core/utils/color_utils.dart';
import '../../../data/models/subject_model.dart';

class SubjectManagementDialog extends ConsumerStatefulWidget {
  final List<SubjectModel> subjects;
  final SubjectModel? selectedSubject;
  final int? activeSubjectId;
  final int activeElapsedMs;
  final ValueChanged<SubjectModel> onSelectSubject;
  final Future<SubjectModel?> Function(String title, int colorInt)
      onCreateSubject;
  final Function(SubjectModel subject) onUpdateSubject;
  final Function(int id, bool archive) onArchiveSubject;
  final Function(int id) onDeleteSubject;

  const SubjectManagementDialog({
    super.key,
    required this.subjects,
    required this.selectedSubject,
    this.activeSubjectId,
    this.activeElapsedMs = 0,
    required this.onSelectSubject,
    required this.onCreateSubject,
    required this.onUpdateSubject,
    required this.onArchiveSubject,
    required this.onDeleteSubject,
  });

  /// Returns the effective study time for [subject] today, adding unsynced
  /// live elapsed time when [subject] is the active timer subject.
  static int effectiveStudyMs(
    SubjectModel subject, {
    int? activeSubjectId,
    int activeElapsedMs = 0,
  }) {
    if (activeSubjectId != null &&
        subject.id == activeSubjectId &&
        activeElapsedMs > 0) {
      return subject.studyMs + activeElapsedMs;
    }
    return subject.studyMs;
  }

  /// Sorts [subjects] by effective today's study time descending with stable
  /// tie-breaking by [SubjectModel.order], then original list index.
  static List<SubjectModel> sortByStudyTime(
    List<SubjectModel> subjects, {
    int? activeSubjectId,
    int activeElapsedMs = 0,
  }) {
    final indexed = [
      for (var i = 0; i < subjects.length; i++)
        (index: i, subject: subjects[i]),
    ];
    indexed.sort((a, b) {
      final aMs = effectiveStudyMs(
        a.subject,
        activeSubjectId: activeSubjectId,
        activeElapsedMs: activeElapsedMs,
      );
      final bMs = effectiveStudyMs(
        b.subject,
        activeSubjectId: activeSubjectId,
        activeElapsedMs: activeElapsedMs,
      );
      final byTime = bMs.compareTo(aMs);
      if (byTime != 0) return byTime;
      final byOrder = a.subject.order.compareTo(b.subject.order);
      if (byOrder != 0) return byOrder;
      return a.index.compareTo(b.index);
    });
    return [for (final item in indexed) item.subject];
  }

  static Future<void> show(
    BuildContext context, {
    required List<SubjectModel> subjects,
    required SubjectModel? selectedSubject,
    int? activeSubjectId,
    int activeElapsedMs = 0,
    required ValueChanged<SubjectModel> onSelectSubject,
    required Future<SubjectModel?> Function(String title, int colorInt)
        onCreateSubject,
    required Function(SubjectModel subject) onUpdateSubject,
    required Function(int id, bool archive) onArchiveSubject,
    required Function(int id) onDeleteSubject,
  }) {
    return showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: SubjectManagementDialog(
          subjects: subjects,
          selectedSubject: selectedSubject,
          activeSubjectId: activeSubjectId,
          activeElapsedMs: activeElapsedMs,
          onSelectSubject: onSelectSubject,
          onCreateSubject: onCreateSubject,
          onUpdateSubject: onUpdateSubject,
          onArchiveSubject: onArchiveSubject,
          onDeleteSubject: onDeleteSubject,
        ),
      ),
    );
  }

  @override
  ConsumerState<SubjectManagementDialog> createState() =>
      _SubjectManagementDialogState();
}

class _SubjectManagementDialogState
    extends ConsumerState<SubjectManagementDialog> {
  final _titleController = TextEditingController();
  int _selectedColorInt = ColorUtils.defaultSubjectColors.first;
  bool _showArchived = false;
  late List<SubjectModel> _localSubjects;

  List<int> get _availableColors => ColorUtils.defaultSubjectColors;

  @override
  void initState() {
    super.initState();
    _localSubjects = List.from(widget.subjects);
  }

  @override
  void didUpdateWidget(SubjectManagementDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.subjects != oldWidget.subjects) {
      _localSubjects = List.from(widget.subjects);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Widget _buildColorGrid(
    int selectedColor,
    ValueChanged<int> onColorSelected, {
    int? preservedCustomColor,
  }) {
    final paletteColors = [
      if (preservedCustomColor != null &&
          !_availableColors.contains(preservedCustomColor))
        preservedCustomColor,
      ..._availableColors,
    ];

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 165),
      child: SingleChildScrollView(
        child: Wrap(
          spacing: 7,
          runSpacing: 7,
          children: paletteColors.map((c) {
            final color = ColorUtils.fromArgbInt(c);
            final isSel = selectedColor == c;
            final checkColor =
                ThemeData.estimateBrightnessForColor(color) == Brightness.dark
                    ? Colors.white
                    : Colors.black87;
            return GestureDetector(
              onTap: () => onColorSelected(c),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSel ? context.appTextPrimary : Colors.transparent,
                    width: isSel ? 2.5 : 0,
                  ),
                ),
                child: isSel
                    ? Icon(Icons.check_rounded, color: checkColor, size: 14)
                    : null,
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showAddSubjectDialog() {
    final t = ref.read(appTranslationProvider);
    _titleController.clear();
    String? errorText;
    bool isSubmitting = false;
    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: context.appCard,
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(t.tr('new_subject', fallback: 'New Subject'),
              style: TextStyle(color: context.appTextPrimary)),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _titleController,
                    style: TextStyle(color: context.appTextPrimary),
                    decoration: InputDecoration(
                      labelText:
                          t.tr('subject_title', fallback: 'Subject Name'),
                      labelStyle: TextStyle(color: context.appTextSecondary),
                      errorText: errorText,
                      filled: true,
                      fillColor: context.appSurface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: context.appBorder),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    t.tr('color', fallback: 'Color'),
                    style: TextStyle(
                        color: context.appTextSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  _buildColorGrid(
                    _selectedColorInt,
                    (c) => setDialogState(() => _selectedColorInt = c),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting ? null : () => Navigator.pop(dialogContext),
              child: Text(t.tr('cancel', fallback: 'Cancel'),
                  style: TextStyle(color: context.appTextMuted)),
            ),
            ElevatedButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      final navigator = Navigator.of(dialogContext);
                      final title = _titleController.text.trim();
                      if (title.isEmpty) {
                        setDialogState(() => errorText = t.tr(
                            'subject_add_dialog_error_short',
                            fallback: 'Must be at least 1 character.'));
                        return;
                      }
                      final normalized = title.toLowerCase();
                      final isDuplicate = _localSubjects.any(
                          (s) => s.title.trim().toLowerCase() == normalized);
                      if (isDuplicate) {
                        setDialogState(() => errorText = t.tr(
                            'subject_add_dialog_error_duplicate',
                            fallback: 'This subject already exists.'));
                        return;
                      }
                      setDialogState(() {
                        errorText = null;
                        isSubmitting = true;
                      });
                      final created =
                          await widget.onCreateSubject(title, _selectedColorInt);
                      if (!mounted) return;
                      if (created != null) {
                        setState(
                            () => _localSubjects = [..._localSubjects, created]);
                      }
                      if (!dialogContext.mounted) return;
                      navigator.pop();
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: context.appPrimary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(t.tr('save', fallback: 'Save'),
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onPrimary)),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditSubjectDialog(SubjectModel subject) {
    final t = ref.read(appTranslationProvider);
    _titleController.text = subject.title;
    int editColorInt = subject.colorInt;
    final initialCustomColor = subject.colorInt;
    String? errorText;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: context.appCard,
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('${t.tr("edit", fallback: "Edit")}: ${subject.title}',
              style: TextStyle(color: context.appTextPrimary)),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _titleController,
                    style: TextStyle(color: context.appTextPrimary),
                    decoration: InputDecoration(
                      labelText:
                          t.tr('subject_title', fallback: 'Subject Name'),
                      labelStyle: TextStyle(color: context.appTextSecondary),
                      errorText: errorText,
                      filled: true,
                      fillColor: context.appSurface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: context.appBorder),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    t.tr('color', fallback: 'Color'),
                    style: TextStyle(
                        color: context.appTextSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  _buildColorGrid(
                    editColorInt,
                    (c) => setDialogState(() => editColorInt = c),
                    preservedCustomColor: initialCustomColor,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(t.tr('cancel', fallback: 'Cancel'),
                  style: TextStyle(color: context.appTextMuted)),
            ),
            ElevatedButton(
              onPressed: () {
                final newTitle = _titleController.text.trim();
                if (newTitle.isEmpty) {
                  setDialogState(() => errorText = t.tr(
                      'subject_add_dialog_error_short',
                      fallback: 'Must be at least 1 character.'));
                  return;
                }
                final normalized = newTitle.toLowerCase();
                final isDuplicate = _localSubjects.any(
                  (s) =>
                      s.id != subject.id &&
                      s.title.trim().toLowerCase() == normalized,
                );
                if (isDuplicate) {
                  setDialogState(() => errorText = t.tr(
                      'subject_add_dialog_error_duplicate',
                      fallback: 'This subject already exists.'));
                  return;
                }
                final updated =
                    subject.copyWith(title: newTitle, colorInt: editColorInt);
                setState(() {
                  _localSubjects = _localSubjects
                      .map((s) => s.id == subject.id ? updated : s)
                      .toList();
                });
                widget.onUpdateSubject(updated);
                Navigator.pop(dialogContext);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: context.appPrimary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(t.tr('save', fallback: 'Save'),
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onPrimary)),
            ),
          ],
        ),
      ),
    );
  }

  void _handleArchive(int subjectId, bool archive) {
    setState(() {
      _localSubjects = _localSubjects.map((s) {
        if (s.id == subjectId) {
          return s.copyWith(isArchived: archive);
        }
        return s;
      }).toList();
    });
    widget.onArchiveSubject(subjectId, archive);
  }

  void _handleDelete(int subjectId) {
    setState(() {
      _localSubjects = _localSubjects.where((s) => s.id != subjectId).toList();
    });
    widget.onDeleteSubject(subjectId);
  }

  String _formatMs(int ms) {
    final m = ms ~/ 60000;
    final h = m ~/ 60;
    if (h > 0) return '${h}h ${m % 60}m';
    return '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(appTranslationProvider);
    final filteredSubjects = SubjectManagementDialog.sortByStudyTime(
      _localSubjects.where((s) => s.isArchived == _showArchived).toList(),
      activeSubjectId: widget.activeSubjectId,
      activeElapsedMs: widget.activeElapsedMs,
    );

    return Dialog(
      backgroundColor: context.appCard.withValues(alpha: 0.85),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: context.appBorder),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.bookmark_outline_rounded,
                      color: context.appPrimary, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      t.tr('manage_subjects', fallback: 'Manage Subjects'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMedium
                          .copyWith(color: context.appTextPrimary),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: context.appTextMuted),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  ChoiceChip(
                    label: Text(t.tr('active', fallback: 'Active')),
                    selected: !_showArchived,
                    selectedColor: context.appPrimary,
                    backgroundColor: context.appSurface,
                    labelStyle: TextStyle(
                        color: !_showArchived
                            ? Theme.of(context).colorScheme.onPrimary
                            : context.appTextMuted),
                    onSelected: (_) => setState(() => _showArchived = false),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(t.tr('archived', fallback: 'Archived')),
                    selected: _showArchived,
                    selectedColor: context.appPrimary,
                    backgroundColor: context.appSurface,
                    labelStyle: TextStyle(
                        color: _showArchived
                            ? Theme.of(context).colorScheme.onPrimary
                            : context.appTextMuted),
                    onSelected: (_) => setState(() => _showArchived = true),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: filteredSubjects.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32.0),
                          child: Text(
                            _showArchived
                                ? t.tr('no_archived_subjects',
                                    fallback: 'No archived subjects.')
                                : t.tr('no_active_subjects',
                                    fallback: 'No active subjects.'),
                            style: TextStyle(color: context.appTextMuted),
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: filteredSubjects.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final subject = filteredSubjects[index];
                          final isSelected =
                              widget.selectedSubject?.id == subject.id;
                          final displayMs =
                              SubjectManagementDialog.effectiveStudyMs(
                            subject,
                            activeSubjectId: widget.activeSubjectId,
                            activeElapsedMs: widget.activeElapsedMs,
                          );

                          // InkWell hit-tests the whole row; the nested GestureDetector
                          // it replaces only responded where the Text widgets painted.
                          return InkWell(
                            onTap: () {
                              widget.onSelectSubject(subject);
                              Navigator.pop(context);
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? subject.color.withValues(alpha: 0.2)
                                    : context.appSurface.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isSelected
                                      ? subject.color
                                      : context.appBorder,
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 16,
                                    height: 16,
                                    decoration: BoxDecoration(
                                      color: subject.color,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          subject.title,
                                          style: TextStyle(
                                            color: context.appTextPrimary,
                                            fontWeight: isSelected
                                                ? FontWeight.bold
                                                : FontWeight.w500,
                                            fontSize: 15,
                                          ),
                                        ),
                                        Text(
                                          _formatMs(displayMs),
                                          style: TextStyle(
                                              color: context.appTextMuted,
                                              fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: Icon(Icons.edit_outlined,
                                        size: 18,
                                        color: context.appTextSecondary),
                                    tooltip: t.tr('edit_subject',
                                        fallback: 'Edit Subject'),
                                    onPressed: () =>
                                        _showEditSubjectDialog(subject),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      _showArchived
                                          ? Icons.unarchive_outlined
                                          : Icons.archive_outlined,
                                      size: 18,
                                      color: context.appPrimary,
                                    ),
                                    tooltip: _showArchived
                                        ? t.tr('unarchive',
                                            fallback: 'Unarchive')
                                        : t.tr('archive', fallback: 'Archive'),
                                    onPressed: () => _handleArchive(
                                        subject.id, !_showArchived),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        size: 18, color: AppColors.error),
                                    tooltip: t.tr('delete_subject',
                                        fallback: 'Delete Subject'),
                                    onPressed: () => _handleDelete(subject.id),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _showAddSubjectDialog,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: BorderSide(color: context.appPrimary),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: Icon(Icons.add, color: context.appPrimary),
                  label: Text(
                    t.tr('new_subject', fallback: 'New Subject'),
                    style: TextStyle(
                        color: context.appPrimary, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
