import 'package:json_annotation/json_annotation.dart';

part 'experience.g.dart';

/// Portfolio experience entry synchronized with Django REST Framework
/// `/api/v1/experiences/` (`ExperienceSerializer`).
@JsonSerializable(fieldRename: FieldRename.snake)
class Experience {
  const Experience({
    required this.title,
    required this.description,
    required this.category,
    this.id,
    this.thumbnail,
    this.startedAt,
    this.endedAt,
    this.period = '',
    this.isOngoing = true,
    this.starsCount = 0,
    this.isStarred = false,
  });

  factory Experience.fromJson(Map<String, dynamic> json) =>
      _$ExperienceFromJson(json);

  /// Pilihan kategori resmi sesuai `Experience.EXPERIENCE_CHOICES` di Django.
  static const Map<String, String> categoryLabels = {
    'organization': 'Organization',
    'ambassador': 'Ambassador',
    'committee': 'Committee',
    'internship': 'Internship',
    'volunteer': 'Volunteer',
    'research': 'Research',
  };

  String get categoryDisplay => categoryLabels[category] ?? category;

  @JsonKey(includeToJson: false)
  final String? id;

  final String title;
  final String description;
  final String category;

  @JsonKey(includeIfNull: false)
  final String? thumbnail;

  @JsonKey(includeToJson: false)
  final String? startedAt;

  @JsonKey(includeIfNull: false)
  final String? endedAt;

  @JsonKey(includeToJson: false, defaultValue: '')
  final String period;

  @JsonKey(includeToJson: false, defaultValue: true)
  final bool isOngoing;

  @JsonKey(includeToJson: false, defaultValue: 0)
  final int starsCount;

  @JsonKey(includeToJson: false, defaultValue: false)
  final bool isStarred;

  Experience copyWith({
    String? id,
    String? title,
    String? description,
    String? category,
    String? thumbnail,
    String? startedAt,
    String? endedAt,
    String? period,
    bool? isOngoing,
    int? starsCount,
    bool? isStarred,
  }) {
    return Experience(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      thumbnail: thumbnail ?? this.thumbnail,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      period: period ?? this.period,
      isOngoing: isOngoing ?? this.isOngoing,
      starsCount: starsCount ?? this.starsCount,
      isStarred: isStarred ?? this.isStarred,
    );
  }

  Map<String, dynamic> toJson() => _$ExperienceToJson(this);
}
