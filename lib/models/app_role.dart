enum AppRole {
  unset('unset'),
  parent('parent'),
  child('child');

  const AppRole(this.value);
  final String value;

  static AppRole fromString(String? raw) {
    return switch (raw) {
      'parent' => AppRole.parent,
      'child' => AppRole.child,
      _ => AppRole.unset,
    };
  }
}
