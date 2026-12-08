/// Strips balanced outermost parentheses `( ... )` when they enclose the entire
/// expression (e.g. `(P ∧ Q)` -> `P ∧ Q`, while `(A ∧ B) → C` stays unchanged).
String _stripOuterParens(String raw) {
  var s = raw.trim();
  while (s.length >= 2 && s.startsWith('(') && s.endsWith(')')) {
    var depth = 0;
    var wrapsAll = true;
    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      if (ch == '(' || ch == '[' || ch == '{') {
        depth++;
      } else if (ch == ')' || ch == ']' || ch == '}') {
        depth--;
      }
      if (depth == 0 && i < s.length - 1) {
        wrapsAll = false;
        break;
      }
    }
    if (!wrapsAll) break;
    s = s.substring(1, s.length - 1).trim();
  }
  return s;
}

/// Checks whether [token] appears at bracket depth 0 inside [expr].
bool _hasTopLevelToken(String expr, String token) {
  var depth = 0;
  for (var i = 0; i <= expr.length - token.length; i++) {
    final ch = expr[i];
    if (ch == '(' || ch == '[' || ch == '{') {
      depth++;
    } else if (ch == ')' || ch == ']' || ch == '}') {
      if (depth > 0) depth--;
    } else if (depth == 0 && expr.startsWith(token, i)) {
      return true;
    }
  }
  return false;
}

/// Pure balanced-parenthesis check for whether the `intro (auto)` quick chip
/// applies to [goal] (`→`, `∀`, `⊆`, leading `¬`, or top-level `≠`).
bool canQuickIntroForGoal(String goal) {
  final s = _stripOuterParens(goal);
  if (s.isEmpty) return false;
  if (s.startsWith('∀') || s.startsWith('¬')) return true;
  return _hasTopLevelToken(s, '→') ||
      _hasTopLevelToken(s, '⊆') ||
      _hasTopLevelToken(s, '≠');
}

/// Pure balanced-parenthesis check for whether the `constructor` quick chip
/// applies to [goal] (top-level `∧` or `↔` ONLY when the goal does not start
/// with `∀` and has no top-level `→`).
bool canQuickConstructorForGoal(String goal) {
  final s = _stripOuterParens(goal);
  if (s.isEmpty) return false;
  if (s.startsWith('∀') || _hasTopLevelToken(s, '→')) return false;
  return _hasTopLevelToken(s, '∧') || _hasTopLevelToken(s, '↔');
}
