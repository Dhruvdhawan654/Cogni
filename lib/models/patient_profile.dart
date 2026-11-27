class PatientProfile {
  final String id;
  final DateTime? createdAt;
  final String name;
  final int age;
  final String gender;

  const PatientProfile({
    required this.id,
    this.createdAt,
    required this.name,
    required this.age,
    required this.gender,
  });

  factory PatientProfile.fromMap(Map<String, dynamic> map) {
    return PatientProfile(
      id: map['id'] as String,
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
      name: (map['name'] as String?) ?? '',
      age: (map['age'] is int)
          ? map['age'] as int
          : int.tryParse(map['age']?.toString() ?? '0') ?? 0,
      gender: (map['gender'] as String?) ?? 'Not Specified',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name.trim(),
      'age': age,
      'gender': gender.trim(),
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  PatientProfile copyWith({
    String? id,
    DateTime? createdAt,
    String? name,
    int? age,
    String? gender,
  }) {
    return PatientProfile(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      name: name ?? this.name,
      age: age ?? this.age,
      gender: gender ?? this.gender,
    );
  }
}
