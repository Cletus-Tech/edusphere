import 'package:equatable/equatable.dart';
import '../core/constants/app_constants.dart';
import 'firestore_model.dart';

/// Admin-defined topic/aspect catalogue for one exam-board subject.
/// Stored in the shared lenora_documents collection through BaseRepository.
class QuestionTaxonomyModel extends Equatable implements FirestoreModel {
  final String taxonomyId;
  final String courseId;
  final String categoryId;
  final String topic;
  final String? aspect;
  final bool isActive;

  const QuestionTaxonomyModel({
    required this.taxonomyId,
    required this.courseId,
    required this.categoryId,
    required this.topic,
    this.aspect,
    this.isActive = true,
  });

  factory QuestionTaxonomyModel.fromMap(Map<String, dynamic> map, String id) => QuestionTaxonomyModel(
        taxonomyId: id,
        courseId: map['courseId'] as String? ?? '',
        categoryId: map['categoryId'] as String? ?? '',
        topic: map['topic'] as String? ?? '',
        aspect: map['aspect'] as String?,
        isActive: map['isActive'] as bool? ?? true,
      );

  @override
  Map<String, dynamic> toMap() => {
        'courseId': courseId,
        'categoryId': categoryId,
        'topic': topic,
        'aspect': aspect,
        'isActive': isActive,
      };

  @override
  String get id => taxonomyId;

  @override
  List<Object?> get props => [taxonomyId, courseId, categoryId, topic, aspect, isActive];
}
