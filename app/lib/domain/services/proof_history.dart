import '../models/step_node.dart';

class ProofHistoryEntry {
  const ProofHistoryEntry({
    required this.steps,
    required this.focusedBranchKey,
    required this.focusedStepKey,
    this.expandedSolvedBranches = const <String>{},
  });

  final List<StepNode> steps;
  final String focusedBranchKey;
  final String? focusedStepKey;
  final Set<String> expandedSolvedBranches;
}

/// Bounded immutable Undo/Redo stack for Scratch proof editing.
class ProofHistory {
  ProofHistory({this.maxEntries = 50});

  final int maxEntries;
  final List<ProofHistoryEntry> _undoStack = <ProofHistoryEntry>[];
  final List<ProofHistoryEntry> _redoStack = <ProofHistoryEntry>[];

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
  int get undoLength => _undoStack.length;
  int get redoLength => _redoStack.length;

  void record(ProofHistoryEntry entry) {
    _undoStack.add(entry);
    if (_undoStack.length > maxEntries) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  ProofHistoryEntry? undo(ProofHistoryEntry current) {
    if (_undoStack.isEmpty) return null;
    _redoStack.add(current);
    return _undoStack.removeLast();
  }

  ProofHistoryEntry? redo(ProofHistoryEntry current) {
    if (_redoStack.isEmpty) return null;
    _undoStack.add(current);
    return _redoStack.removeLast();
  }

  void clear() {
    _undoStack.clear();
    _redoStack.clear();
  }
}
