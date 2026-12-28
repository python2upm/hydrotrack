void validateNonEmpty(String value, String fieldName) {
  if (value.trim().isEmpty) {
    throw ArgumentError.value(value, fieldName, 'must not be empty');
  }
}

void validateRange(int value, int min, int max, String fieldName) {
  if (value < min || value > max) {
    throw ArgumentError.value(
      value,
      fieldName,
      'must be between $min and $max',
    );
  }
}

void validateAllowed<T>(T value, Iterable<T> allowed, String fieldName) {
  if (!allowed.contains(value)) {
    throw ArgumentError.value(
      value,
      fieldName,
      'must be one of: ${allowed.join(', ')}',
    );
  }
}

void validateDate(String value, [String fieldName = 'date']) {
  final RegExp pattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  if (!pattern.hasMatch(value)) {
    throw ArgumentError.value(value, fieldName, 'must use yyyy-MM-dd');
  }
}

void validateTime(String value, [String fieldName = 'time']) {
  final RegExp pattern = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
  if (!pattern.hasMatch(value)) {
    throw ArgumentError.value(value, fieldName, 'must use HH:mm');
  }
}
