import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters.dart';
import '../../data/database.dart';
import '../../providers/app_providers.dart';
import '../theme.dart';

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
    final created =
        await ref.read(syncEngineProvider).noteSync.createNote(title: '', body: '');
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
    final notes = notesAsync.valueOrNull ?? const [];

    // Keep open note updated live when remote edits arrive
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
        final isWide = constraints.maxWidth > 680;
        final listPane = _NotesListPane(
          notes: notes,
          selectedId: _selectedNoteId,
          lastLatencyMs: snap?.opSyncLatency.lastMs,
          onCreate: _createNote,
          onSelect: _selectNote,
          onDelete: _deleteNote,
        );
        final editorPane = _NoteEditorPane(
          noteId: _selectedNoteId,
          titleCtrl: _titleCtrl,
          bodyCtrl: _bodyCtrl,
          onChanged: _onChanged,
          onDelete: _selectedNoteId != null
              ? () => _deleteNote(_selectedNoteId!)
              : null,
          onBack: isWide ? null : () => setState(() => _selectedNoteId = null),
        );

        if (isWide) {
          return Row(
            children: [
              SizedBox(width: 320, child: listPane),
              const VerticalDivider(width: 1),
              Expanded(child: editorPane),
            ],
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
    required this.lastLatencyMs,
    required this.onCreate,
    required this.onSelect,
    required this.onDelete,
  });

  final List<Note> notes;
  final String? selectedId;
  final double? lastLatencyMs;
  final VoidCallback onCreate;
  final void Function(Note) onSelect;
  final void Function(String) onDelete;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 10),
          child: Row(
            children: [
              const Text(
                'Shared Notes',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              if (lastLatencyMs != null)
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Synced ${formatMs(lastLatencyMs)}',
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppTheme.accent,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              IconButton.filled(
                onPressed: onCreate,
                icon: const Icon(Icons.add, size: 20),
                tooltip: 'New note',
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: notes.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.note_add_outlined,
                          size: 40, color: AppTheme.textSecondary),
                      const SizedBox(height: 10),
                      const Text(
                        'No notes yet',
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: onCreate,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Create note'),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(10),
                  itemCount: notes.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final n = notes[index];
                    final selected = n.id == selectedId;
                    return Material(
                      color: selected
                          ? AppTheme.accent.withValues(alpha: 0.12)
                          : AppTheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: selected ? AppTheme.accent : AppTheme.border,
                          ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                n.title.isEmpty ? 'Untitled' : n.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 14),
                              ),
                            ),
                            if (n.conflictOfId != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color:
                                      AppTheme.warning.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'conflict',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: AppTheme.warning,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        subtitle: Text(
                          n.body.isEmpty ? 'No content' : n.body,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, color: AppTheme.textSecondary),
                        ),
                        onTap: () => onSelect(n),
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
    required this.titleCtrl,
    required this.bodyCtrl,
    required this.onChanged,
    required this.onDelete,
    this.onBack,
  });

  final String? noteId;
  final TextEditingController titleCtrl;
  final TextEditingController bodyCtrl;
  final VoidCallback onChanged;
  final VoidCallback? onDelete;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    if (noteId == null) {
      return const Center(
        child: Text(
          'Select or create a note.\nChanges save locally first and sync in ~20 ms bursts.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppTheme.textSecondary),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            children: [
              if (onBack != null)
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: onBack,
                ),
              Expanded(
                child: TextField(
                  controller: titleCtrl,
                  onChanged: (_) => onChanged(),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Note title',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
              if (onDelete != null)
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: AppTheme.danger),
                  tooltip: 'Delete note',
                  onPressed: onDelete,
                ),
            ],
          ),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Expanded(
            child: TextField(
              controller: bodyCtrl,
              onChanged: (_) => onChanged(),
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              style: const TextStyle(fontSize: 15, height: 1.5),
              decoration: const InputDecoration(
                hintText: 'Start typing… syncs automatically across your devices.',
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
