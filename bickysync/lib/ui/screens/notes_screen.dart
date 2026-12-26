import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters.dart';
import '../../data/database.dart';
import '../../providers/app_providers.dart';
import '../theme.dart';
import '../widgets/app_ui.dart';

class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  String? _selectedNoteId;
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _bodyCtrl = TextEditingController();
  bool _isLocalEditing = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  void _selectNote(Note note) {
    setState(() {
      _selectedNoteId = note.id;
      _titleCtrl.text = note.title;
      _bodyCtrl.text = note.body;
    });
  }

  Future<void> _createNote() async {
    final created = await ref
        .read(syncEngineProvider)
        .noteSync
        .createNote(title: '', body: '');
    _selectNote(created);
  }

  void _onChanged() {
    final id = _selectedNoteId;
    if (id == null) return;
    _isLocalEditing = true;
    ref.read(syncEngineProvider).noteSync.updateNote(
          id: id,
          title: _titleCtrl.text,
          body: _bodyCtrl.text,
        );
    Future.delayed(const Duration(milliseconds: 80), () {
      _isLocalEditing = false;
    });
  }

  Future<void> _deleteNote(String id) async {
    await ref.read(syncEngineProvider).noteSync.deleteNote(id);
    if (_selectedNoteId == id) {
      setState(() {
        _selectedNoteId = null;
        _titleCtrl.clear();
        _bodyCtrl.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final notesAsync = ref.watch(activeNotesProvider);
    final snap = ref.watch(engineSnapshotProvider).valueOrNull;
    final notes = notesAsync.valueOrNull ?? const <Note>[];

    // Keep the open note updated live when remote edits arrive.
    if (_selectedNoteId != null && !_isLocalEditing) {
      final matching = notes.where((n) => n.id == _selectedNoteId).toList();
      if (matching.isNotEmpty) {
        final remote = matching.first;
        if (_titleCtrl.text != remote.title &&
            FocusScope.of(context).focusedChild == null) {
          _titleCtrl.text = remote.title;
        }
        if (_bodyCtrl.text != remote.body &&
            FocusScope.of(context).focusedChild == null) {
          _bodyCtrl.text = remote.body;
        }
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;
        final selectedMissing = _selectedNoteId != null &&
            !notes.any((n) => n.id == _selectedNoteId);
        if (selectedMissing && !_isLocalEditing) {
          // Note was deleted on another device.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            setState(() {
              _selectedNoteId = null;
              _titleCtrl.clear();
              _bodyCtrl.clear();
            });
          });
        }

        final listPane = _NotesListPane(
          notes: notes,
          selectedId: _selectedNoteId,
          compact: !isWide,
          lastLatencyMs: snap?.opSyncLatency.lastMs,
          onCreate: _createNote,
          onSelect: _selectNote,
        );
        final editorPane = _NoteEditorPane(
          noteId: _selectedNoteId,
          compact: !isWide,
          titleCtrl: _titleCtrl,
          bodyCtrl: _bodyCtrl,
          lastLatencyMs: snap?.opSyncLatency.lastMs,
          onChanged: _onChanged,
          onDelete: _selectedNoteId != null
              ? () => _deleteNote(_selectedNoteId!)
              : null,
          onBack: isWide ? null : () => setState(() => _selectedNoteId = null),
        );

        if (isWide) {
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: kContentMaxWidth),
              child: Row(
                children: [
                  SizedBox(width: 340, child: listPane),
                  const VerticalDivider(width: 1),
                  Expanded(child: editorPane),
                ],
              ),
            ),
          );
        }
        return _selectedNoteId == null ? listPane : editorPane;
      },
    );
  }
}

class _NotesListPane extends StatelessWidget {
  const _NotesListPane({
    required this.notes,
    required this.selectedId,
    required this.compact,
    required this.lastLatencyMs,
    required this.onCreate,
    required this.onSelect,
  });

  final List<Note> notes;
  final String? selectedId;
  final bool compact;
  final double? lastLatencyMs;
  final VoidCallback onCreate;
  final ValueChanged<Note> onSelect;

  @override
  Widget build(BuildContext context) {
    final count = '${notes.length} ${notes.length == 1 ? 'note' : 'notes'}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: compact
              ? const EdgeInsets.fromLTRB(18, 8, 18, 10)
              : const EdgeInsets.fromLTRB(22, 24, 16, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!compact)
                      Text(
                        'Shared notes',
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                    if (!compact) const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          compact ? count : '$count · local-first',
                          style: compact
                              ? Theme.of(context).textTheme.titleMedium
                              : Theme.of(context).textTheme.bodySmall,
                        ),
                        if (lastLatencyMs != null) ...[
                          const SizedBox(width: 8),
                          Pill(
                            label: 'SYNC ${formatMs(lastLatencyMs)}',
                            color: AppTheme.accent,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              FilledButton.tonalIcon(
                onPressed: onCreate,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 46),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                icon: const Icon(Icons.add_rounded, size: 19),
                label: const Text('New note'),
              ),
            ],
          ),
        ),
        Expanded(
          child: notes.isEmpty
              ? EmptyState(
                  icon: Icons.edit_note_rounded,
                  title: 'No notes yet',
                  message:
                      'Write something here. It saves to this device first, then lands on your other device in milliseconds.',
                  actionLabel: 'Create a note',
                  onAction: onCreate,
                )
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 18 : 16,
                    4,
                    compact ? 18 : 16,
                    24,
                  ),
                  itemCount: notes.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final n = notes[index];
                    final selected = n.id == selectedId;
                    return Material(
                      color: selected
                          ? AppTheme.accent.withValues(alpha: 0.09)
                          : AppTheme.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: selected
                              ? AppTheme.accent.withValues(alpha: 0.55)
                              : AppTheme.border,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onSelect(n),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 3,
                                height: 42,
                                margin: const EdgeInsets.only(top: 2, right: 11),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppTheme.accent
                                      : AppTheme.borderStrong,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            n.title.isEmpty
                                                ? 'Untitled note'
                                                : n.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleSmall
                                                ?.copyWith(
                                                  fontSize: 15,
                                                  color: n.title.isEmpty
                                                      ? AppTheme.textSecondary
                                                      : AppTheme.textPrimary,
                                                ),
                                          ),
                                        ),
                                        if (n.conflictOfId != null) ...[
                                          const SizedBox(width: 6),
                                          const Pill(
                                            label: 'CONFLICT COPY',
                                            color: AppTheme.warning,
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      n.body.trim().isEmpty
                                          ? 'No content yet'
                                          : n.body.trim(),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            fontSize: 13.5,
                                            color: AppTheme.textSecondary,
                                            height: 1.4,
                                          ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Edited ${formatRelativeTime(DateTime.fromMillisecondsSinceEpoch(n.updatedAtMs))}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            fontFamily: AppTheme.monoFamily,
                                            fontSize: 10.5,
                                            color: AppTheme.textMuted,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _NoteEditorPane extends StatelessWidget {
  const _NoteEditorPane({
    required this.noteId,
    required this.compact,
    required this.titleCtrl,
    required this.bodyCtrl,
    required this.lastLatencyMs,
    required this.onChanged,
    required this.onDelete,
    this.onBack,
  });

  final String? noteId;
  final bool compact;
  final TextEditingController titleCtrl;
  final TextEditingController bodyCtrl;
  final double? lastLatencyMs;
  final VoidCallback onChanged;
  final VoidCallback? onDelete;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    if (noteId == null) {
      return const EmptyState(
        icon: Icons.sticky_note_2_outlined,
        title: 'Pick a note to start writing',
        message:
            'Changes save locally first and sync to your paired devices in about 20 ms bursts.',
      );
    }

    final horizontal = compact ? 18.0 : 32.0;
    return ColoredBox(
      color: compact ? AppTheme.bg : AppTheme.surface,
      child: Padding(
        padding: EdgeInsets.fromLTRB(horizontal, compact ? 4 : 22, horizontal, 14),
        child: Column(
          children: [
            Row(
              children: [
                if (onBack != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: IconButton(
                      tooltip: 'Back to notes',
                      onPressed: onBack,
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.surfaceElevated,
                        foregroundColor: AppTheme.textPrimary,
                      ),
                      icon: const Icon(Icons.arrow_back_rounded, size: 21),
                    ),
                  ),
                Expanded(
                  child: Text(
                    compact ? 'EDITING' : 'NOTE',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 9.5,
                          color: AppTheme.textMuted,
                        ),
                  ),
                ),
                if (lastLatencyMs != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Pill(
                      label: 'AUTO-SYNC ${formatMs(lastLatencyMs)}',
                      color: AppTheme.accent,
                      icon: Icons.bolt_rounded,
                    ),
                  ),
                if (onDelete != null)
                  IconButton(
                    tooltip: 'Delete note',
                    onPressed: onDelete,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppTheme.danger,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: titleCtrl,
              onChanged: (_) => onChanged(),
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontSize: compact ? 28 : 34,
                    height: 1.1,
                  ),
              decoration: InputDecoration(
                hintText: 'Note title',
                hintStyle: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontSize: compact ? 28 : 34,
                      height: 1.1,
                      color: AppTheme.textMuted.withValues(alpha: 0.7),
                    ),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            Container(height: 1, color: AppTheme.border),
            const SizedBox(height: 12),
            Expanded(
              child: TextField(
                controller: bodyCtrl,
                onChanged: (_) => onChanged(),
                maxLines: null,
                expands: true,
                textCapitalization: TextCapitalization.sentences,
                textAlignVertical: TextAlignVertical.top,
                keyboardType: TextInputType.multiline,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontSize: 16.5,
                      height: 1.62,
                    ),
                decoration: InputDecoration(
                  hintText:
                      'Start writing. It saves on this device and syncs automatically.',
                  hintStyle: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontSize: 16.5,
                        height: 1.62,
                        color: AppTheme.textMuted.withValues(alpha: 0.75),
                      ),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
