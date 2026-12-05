class Student {
  const Student({
    required this.id,
    required this.rollNumber,
    required this.name,
  });

  final String id;
  final int rollNumber;
  final String name;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Student &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          rollNumber == other.rollNumber &&
          name == other.name;

  @override
  int get hashCode => Object.hash(id, rollNumber, name);
}
