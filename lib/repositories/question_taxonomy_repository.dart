import '../core/constants/app_constants.dart';
import '../models/question_taxonomy_model.dart';
import 'base_repository.dart';

class QuestionTaxonomyRepository extends BaseRepository<QuestionTaxonomyModel> {
  QuestionTaxonomyRepository() : super(AppConstants.questionTaxonomyCollection);

  @override
  QuestionTaxonomyModel fromMap(Map<String, dynamic> map, String id) =>
      QuestionTaxonomyModel.fromMap(map, id);

  Stream<List<QuestionTaxonomyModel>> watchBySubject(String courseId) => streamCollection(
        query: (q) => q.where('courseId', isEqualTo: courseId).where('isActive', isEqualTo: true).orderBy('topic'),
      );
}
