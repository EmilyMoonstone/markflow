/// Stable identifiers and generators for document blocks.
class MarkflowBlockId {
  const MarkflowBlockId(this.value);

  final String value;

  @override
  bool operator ==(Object other) {
    return other is MarkflowBlockId && other.value == value;
  }

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}

/// Allocates monotonically increasing block ids.
class MarkflowBlockIdGenerator {
  MarkflowBlockIdGenerator({int start = 1}) : _next = start;

  int _next;

  /// Returns the next unique block id.
  MarkflowBlockId nextId() {
    final id = MarkflowBlockId('b$_next');
    _next += 1;
    return id;
  }

  /// Returns a copy of the generator at the current sequence value.
  MarkflowBlockIdGenerator clone() => MarkflowBlockIdGenerator(start: _next);
}
