/// Depth- and node-bounded algebraic expression AST matching Lean's `Engine.Ast.SafeTerm`.
sealed class SafeTerm {
  const SafeTerm();

  static const int maxDepth = 5;
  static const int maxNodes = 24;
  static const int maxNumericLit = 50;
  static const int maxIdentLen = 64;

  static const Set<String> reservedKeywords = {
    'sorry',
    'admit',
    'rfl',
    'nomatch',
    'nofun',
    'opaque',
    'by',
    'let',
    'fun',
    'match',
    'with',
    'where',
    'in',
    'do',
    'if',
    'then',
    'else',
    'have',
    'show',
    'from',
    'theorem',
    'def',
    'lemma',
    'axiom',
    'forall',
    'exists',
    'class',
    'instance',
    'structure',
    'inductive',
    'section',
    'end',
    'namespace',
    'open',
    'import',
    'calc',
    'syntax',
    'macro',
    'set_option',
    'at',
    'using',
    'mut',
    'return',
    'for',
    'while',
    'repeat',
    'try',
    'catch',
    'finally',
    'variable',
    'universe',
    'abbrev',
    'example',
    'Type',
    'Prop',
    'Sort',
    'true',
    'false',
  };

  static const Set<String> operatorHeads = {
    '+',
    '-',
    '*',
    '^',
    '•',
    '∩',
    '∪',
    'succ',
    'pred',
    'is_zero',
    'applyMap',
    'max',
    'rhalf',
  };

  static const Set<String> _infixOps = {'+', '-', '*', '^', '•', '∩', '∪'};

  static final RegExp _wsRe = RegExp(r'\s+');
  static final RegExp _tokenRe = RegExp(
    r'\(|\)|[+*\^•∩∪-]'
    r'|[A-Za-z_\u0391-\u03A1\u03A3-\u03A9\u03B1-\u03C9]'
    r'[A-Za-z0-9_\u0391-\u03A1\u03A3-\u03A9\u03B1-\u03C9'
    "'"
    r']*'
    r'|\d+',
  );
  static final RegExp _digitsOnlyRe = RegExp(r'^\d+$');
  static final RegExp _safeIdentRe = RegExp(
    r'^[A-Za-z_\u0391-\u03A1\u03A3-\u03A9\u03B1-\u03C9]'
    r'[A-Za-z0-9_\u0391-\u03A1\u03A3-\u03A9\u03B1-\u03C9'
    "'"
    r']*$',
  );

  static bool _isValidAtomToken(String t) {
    if (t.isEmpty || t.length > maxIdentLen) return false;
    if (_digitsOnlyRe.hasMatch(t)) {
      final val = int.tryParse(t);
      return val != null && val >= 0 && val <= maxNumericLit;
    }
    return _safeIdentRe.hasMatch(t) && !reservedKeywords.contains(t);
  }

  static bool _isValidAppHead(String h) {
    if (h.isEmpty || h.length > maxIdentLen) return false;
    if (operatorHeads.contains(h)) return true;
    return _safeIdentRe.hasMatch(h) && !reservedKeywords.contains(h);
  }

  /// Matches Lean's `isSafeIdent` (`<= 64` chars, alpha/underscore/Greek start).
  static bool isSafeIdent(String raw) {
    final s = raw.trim();
    if (s.isEmpty || s.length > maxIdentLen) return false;
    return _safeIdentRe.hasMatch(s);
  }

  /// Matches Lean's `isSafeUserBinder` (rejects leading `_` and reserved keywords).
  static bool isSafeUserBinder(String raw) {
    final s = raw.trim();
    if (!isSafeIdent(s)) return false;
    if (s.startsWith('_')) return false;
    return !reservedKeywords.contains(s);
  }

  int get depth => switch (this) {
        SafeAtom() => 0,
        SafeApp(:final args) =>
          1 + args.fold<int>(0, (acc, a) => a.depth > acc ? a.depth : acc),
      };

  int get nodeCount => switch (this) {
        SafeAtom() => 1,
        SafeApp(:final args) =>
          1 + args.fold<int>(0, (acc, a) => acc + a.nodeCount),
      };

  Object toJson();

  String format({bool parenthesize = false}) => switch (this) {
        SafeAtom(:final token) => token,
        SafeApp(:final head, :final args) =>
          _formatApp(head, args, parenthesize),
      };

  static String _formatApp(
    String head,
    List<SafeTerm> args,
    bool parenthesize,
  ) {
    String wrap(String s) => parenthesize ? '($s)' : s;
    if (_infixOps.contains(head) && args.length == 2) {
      return wrap(
        '${args[0].format(parenthesize: true)} $head ${args[1].format(parenthesize: true)}',
      );
    }
    if (head == '-' && args.length == 1) {
      return wrap('-${args[0].format(parenthesize: true)}');
    }
    if (args.isEmpty) return head;
    final rendered = args.map((a) => a.format(parenthesize: true)).join(' ');
    return wrap('$head $rendered');
  }

  static SafeTerm? fromJson(Object? raw, {int currentDepth = 0}) {
    if (raw == null || currentDepth > maxDepth) return null;
    if (raw is SafeTerm) return raw;
    if (raw is String) {
      final t = raw.trim();
      if (!_isValidAtomToken(t)) return null;
      return SafeAtom(t);
    }
    if (raw is int) {
      if (raw < 0 || raw > maxNumericLit) return null;
      return SafeAtom(raw.toString());
    }
    if (raw is Map<String, dynamic>) {
      final atomRaw = raw['atom'];
      if (atomRaw is String) {
        final t = atomRaw.trim();
        if (!_isValidAtomToken(t)) return null;
        return SafeAtom(t);
      }
      if (atomRaw is int) {
        if (atomRaw < 0 || atomRaw > maxNumericLit) return null;
        return SafeAtom(atomRaw.toString());
      }
      final rawHead = raw['head'] ?? raw['op'];
      if (rawHead is! String) return null;
      final head = rawHead.trim();
      if (!_isValidAppHead(head)) return null;
      final rawArgs = raw['args'];
      if (rawArgs != null && rawArgs is! List<dynamic>) return null;
      final parsedArgs = <SafeTerm>[];
      if (rawArgs is List<dynamic>) {
        if (rawArgs.length > maxNodes) return null;
        for (final item in rawArgs) {
          final arg = fromJson(item, currentDepth: currentDepth + 1);
          if (arg == null) return null;
          parsedArgs.add(arg);
        }
      }
      final node = SafeApp(head, parsedArgs);
      if (node.depth > maxDepth || node.nodeCount > maxNodes) return null;
      return node;
    }
    return null;
  }

  static List<String> _tokenizeStrict(String input) {
    final tokens = <String>[];
    var i = 0;
    while (i < input.length) {
      final wsMatch = _wsRe.matchAsPrefix(input, i);
      if (wsMatch != null) {
        i = wsMatch.end;
        continue;
      }
      final tokMatch = _tokenRe.matchAsPrefix(input, i);
      if (tokMatch == null) {
        throw FormatException(
          'Unexpected character "${input[i]}" at position $i',
        );
      }
      final tok = tokMatch.group(0)!;
      if (_digitsOnlyRe.hasMatch(tok)) {
        final val = int.tryParse(tok);
        if (val == null || val > maxNumericLit) {
          throw FormatException(
            'Numeric literal "$tok" exceeds max ($maxNumericLit)',
          );
        }
      } else if (tok.length > maxIdentLen) {
        throw FormatException(
          'Identifier "$tok" exceeds max length ($maxIdentLen)',
        );
      } else if (_safeIdentRe.hasMatch(tok) && reservedKeywords.contains(tok)) {
        throw FormatException(
          'Reserved keyword "$tok" is not allowed in expressions',
        );
      }
      tokens.add(tok);
      i = tokMatch.end;
    }
    return tokens;
  }

  /// Strictly parses an expression into [SafeTerm], throwing [FormatException] on any
  /// syntax error, non-identifier curried head, or Lean AST limit violation.
  ///
  /// Precedence (highest -> lowest):
  ///   atom / parens -> function application (flattening curried `(f a) b` -> `SafeApp('f', [a, b])`)
  ///   -> power `^` (right-assoc) -> unary `-` (`-a ^ 2` == `-(a ^ 2)`)
  ///   -> mul `*`, `•`, `∩` -> add `+`, `-`, `∪`.
  static SafeTerm parse(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Expression cannot be empty');
    }

    final tokens = _tokenizeStrict(trimmed);
    if (tokens.isEmpty) {
      throw const FormatException('Expression cannot be empty');
    }

    var pos = 0;
    late SafeTerm Function() parseAdd;
    late SafeTerm Function() parseUnary;

    SafeTerm parseAtomOrParen() {
      if (pos >= tokens.length) {
        throw const FormatException('Unexpected end of expression');
      }
      final tok = tokens[pos];
      if (tok == '(') {
        pos++;
        final inner = parseAdd();
        if (pos >= tokens.length || tokens[pos] != ')') {
          throw const FormatException('Unclosed parenthesis "("');
        }
        pos++;
        return inner;
      }
      if (const [')', '+', '-', '*', '^', '•', '∩', '∪'].contains(tok)) {
        throw FormatException('Unexpected operator "$tok"');
      }
      pos++;
      return SafeAtom(tok);
    }

    bool canStartArg(String tok) =>
        tok != ')' && !const ['+', '-', '*', '^', '•', '∩', '∪'].contains(tok);

    SafeTerm parseApp() {
      final first = parseAtomOrParen();
      if (pos >= tokens.length || !canStartArg(tokens[pos])) {
        return first;
      }

      // Flatten curried identifier applications `(f a) b` -> `SafeApp('f', [a, b])`
      // while rejecting numeric or infix/unary operator heads like `0 1` or `(a + b) c`.
      String head;
      List<SafeTerm> args;
      switch (first) {
        case SafeAtom(:final token):
          if (_digitsOnlyRe.hasMatch(token)) {
            throw FormatException(
                'Cannot apply arguments to numeric literal "$token"');
          }
          head = token;
          args = <SafeTerm>[];
        case SafeApp(head: final h, args: final existingArgs):
          if (_infixOps.contains(h)) {
            throw FormatException(
                'Cannot apply arguments to operator expression "$h"');
          }
          head = h;
          args = List<SafeTerm>.of(existingArgs);
      }

      while (pos < tokens.length && canStartArg(tokens[pos])) {
        args.add(parseAtomOrParen());
      }
      return SafeApp(head, args);
    }

    SafeTerm parsePow() {
      final left = parseApp();
      if (pos < tokens.length && tokens[pos] == '^') {
        pos++;
        final right = parseUnary();
        return SafeApp('^', [left, right]);
      }
      return left;
    }

    parseUnary = () {
      if (pos < tokens.length && tokens[pos] == '-') {
        pos++;
        final inner = parseUnary();
        return SafeApp('-', [inner]);
      }
      return parsePow();
    };

    SafeTerm parseMul() {
      var left = parseUnary();
      while (
          pos < tokens.length && const ['*', '•', '∩'].contains(tokens[pos])) {
        final op = tokens[pos++];
        final right = parseUnary();
        left = SafeApp(op, [left, right]);
      }
      return left;
    }

    parseAdd = () {
      var left = parseMul();
      while (
          pos < tokens.length && const ['+', '-', '∪'].contains(tokens[pos])) {
        final op = tokens[pos++];
        final right = parseMul();
        left = SafeApp(op, [left, right]);
      }
      return left;
    };

    final res = parseAdd();
    if (pos != tokens.length) {
      throw FormatException('Unexpected token "${tokens[pos]}"');
    }
    if (res.depth > maxDepth) {
      throw const FormatException('Expression exceeds max depth ($maxDepth)');
    }
    if (res.nodeCount > maxNodes) {
      throw const FormatException('Expression exceeds max nodes ($maxNodes)');
    }
    return res;
  }

  static SafeTerm? tryParse(String input) {
    try {
      return parse(input);
    } on FormatException {
      return null;
    }
  }

  /// Splits and strictly parses whitespace-separated, parenthesis-aware argument lists
  /// such as `(b ^ d) a b` or `(a * a) (a * b)`.
  static List<SafeTerm>? parseArgList(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return const [];

    final segments = <String>[];
    final buf = StringBuffer();
    var depth = 0;

    for (var i = 0; i < trimmed.length; i++) {
      final ch = trimmed[i];
      if (ch == '(') {
        depth++;
        buf.write(ch);
      } else if (ch == ')') {
        depth--;
        if (depth < 0) return null;
        buf.write(ch);
      } else if (_wsRe.hasMatch(ch) && depth == 0) {
        if (buf.isNotEmpty) {
          segments.add(buf.toString());
          buf.clear();
        }
      } else {
        buf.write(ch);
      }
    }
    if (depth != 0) return null;
    if (buf.isNotEmpty) segments.add(buf.toString());

    final result = <SafeTerm>[];
    for (final seg in segments) {
      final parsed = tryParse(seg);
      if (parsed == null) return null;
      result.add(parsed);
    }
    return result;
  }
}

final class SafeAtom extends SafeTerm {
  const SafeAtom(this.token);

  final String token;

  @override
  Object toJson() => token;

  @override
  bool operator ==(Object other) => other is SafeAtom && other.token == token;

  @override
  int get hashCode => token.hashCode;

  @override
  String toString() => token;
}

final class SafeApp extends SafeTerm {
  const SafeApp(this.head, this.args);

  final String head;
  final List<SafeTerm> args;

  @override
  Object toJson() => <String, dynamic>{
        SafeTerm.operatorHeads.contains(head) ? 'op' : 'head': head,
        'args': args.map((a) => a.toJson()).toList(),
      };

  @override
  bool operator ==(Object other) {
    if (other is! SafeApp ||
        other.head != head ||
        other.args.length != args.length) {
      return false;
    }
    for (var i = 0; i < args.length; i++) {
      if (args[i] != other.args[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(head, Object.hashAll(args));

  @override
  String toString() => format();
}
