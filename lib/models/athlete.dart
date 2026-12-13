enum Gender { male, female }

class Athlete {
  final String id;
  final String name;
  final String country;
  final String continent;
  final List<String> disciplines;
  final int age;
  final String? photoUrl;
  final Map<String, String>? personalRecords;
  final Gender gender;

  Athlete({
    required this.id,
    required this.name,
    required this.country,
    required this.continent,
    required this.disciplines,
    required this.age,
    required this.gender,
    this.photoUrl,
    this.personalRecords,
  });

  factory Athlete.fromJson(Map<String, dynamic> json) {
    return Athlete(
      id: json['id'] as String,
      name: json['name'] as String,
      country: json['country'] as String,
      continent: json['continent'] as String,
      disciplines: _parseDisciplines(json['disciplines']),
      age: json['age'] as int,
      gender: json['gender'] == 'female' ? Gender.female : Gender.male,
      photoUrl: json['photoUrl'] as String?,
      personalRecords: json['personalRecords'] != null
          ? Map<String, String>.from(json['personalRecords'])
          : null,
    );
  }

  static List<String> _parseDisciplines(dynamic value) {
    if (value is! List) return <String>[];
    return value.map((discipline) => discipline.toString()).toList();
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'country': country,
      'continent': continent,
      'disciplines': disciplines,
      'age': age,
      'gender': gender == Gender.female ? 'female' : 'male',
      'photoUrl': photoUrl,
      'personalRecords': personalRecords,
    };
  }

  /// Get personal record for a specific discipline
  String? getPersonalRecord(String discipline) {
    return personalRecords?[discipline];
  }

  /// Check if athlete has a personal record in a specific discipline
  bool hasPersonalRecord(String discipline) {
    return personalRecords?.containsKey(discipline) ?? false;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Athlete && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() {
    return 'Athlete(id: $id, name: $name, country: $country, continent: $continent, disciplines: $disciplines, age: $age)';
  }
}
