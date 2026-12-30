/// Deterministic, offline topic suggestions for imported JAMB questions.
/// This is a rules/keyword matcher, not an AI service. Low-confidence or
/// ambiguous questions are deliberately left for administrator review.
class JambTopicSuggestion {
  final String topic;
  final String? aspect;
  final int matchedTerms;
  const JambTopicSuggestion(this.topic, {this.aspect, required this.matchedTerms});
}

class JambQuestionTopicClassifier {
  const JambQuestionTopicClassifier();

  static const Map<String, Map<String, List<String>>> _rules = {
    'use of english': {
      'Comprehension': ['passage', 'according to the passage', 'the writer', 'the author', 'paragraph', 'implied', 'inference'],
      'Lexis and Structure': ['synonym', 'antonym', 'opposite in meaning', 'nearest in meaning', 'word that best', 'phrasal verb', 'idiom', 'stress pattern', 'vowel sound', 'consonant sound', 'rhyme'],
      'Grammar': ['parts of speech', 'preposition', 'conjunction', 'tense', 'subject-verb', 'plural', 'punctuation', 'clause', 'sentence', 'verb', 'adjective', 'adverb'],
      'JAMB Novel': ['wounds to wings', 'novel', 'chapter', 'protagonist', 'narrator', 'character', 'in the story', 'according to the novel'],
    },
    'mathematics': {
      'Number and Numeration': ['number base', 'binary', 'indices', 'logarithm', 'surds', 'fractions', 'modulus'],
      'Algebra': ['quadratic', 'simultaneous equation', 'inequality', 'factorise', 'factorize', 'polynomial', 'linear equation'],
      'Geometry and Trigonometry': ['angle', 'triangle', 'circle', 'bearing', 'sine', 'cosine', 'tangent', 'polygon'],
      'Calculus': ['differentiate', 'derivative', 'integration', 'integrate', 'gradient', 'maximum point', 'minimum point'],
      'Statistics and Probability': ['probability', 'mean', 'median', 'mode', 'variance', 'standard deviation', 'frequency table'],
    },
    'biology': {
      'Cell Biology': ['cell', 'organelle', 'mitochondrion', 'nucleus', 'cell membrane', 'cytoplasm'],
      'Ecology': ['ecosystem', 'food chain', 'food web', 'habitat', 'population', 'community', 'conservation'],
      'Genetics and Evolution': ['gene', 'chromosome', 'heredity', 'allele', 'genotype', 'phenotype', 'mutation', 'evolution'],
      'Human Physiology': ['respiration', 'circulation', 'digestion', 'excretion', 'nervous system', 'hormone'],
      'Reproduction': ['fertilization', 'fertilisation', 'pollination', 'menstruation', 'reproduction', 'embryo'],
    },
    'chemistry': {
      'Atomic Structure and Bonding': ['atom', 'electron', 'proton', 'neutron', 'isotope', 'ionic bond', 'covalent bond'],
      'Acids, Bases and Salts': ['acid', 'alkali', 'base', 'neutralization', 'neutralisation', 'ph value', 'salt'],
      'Organic Chemistry': ['alkane', 'alkene', 'alkyne', 'hydrocarbon', 'functional group', 'benzene', 'ester'],
      'Stoichiometry': ['mole', 'molar mass', 'molarity', 'empirical formula', 'molecular formula', 'concentration'],
      'Electrochemistry': ['electrolysis', 'electrode', 'oxidation', 'reduction', 'electrochemical'],
    },
    'physics': {
      'Mechanics': ['velocity', 'acceleration', 'displacement', 'momentum', 'force', 'friction', 'projectile', 'work done'],
      'Waves and Optics': ['wavelength', 'frequency', 'refraction', 'reflection', 'diffraction', 'lens', 'sound wave'],
      'Electricity and Magnetism': ['resistance', 'current', 'voltage', 'circuit', 'capacitor', 'magnetic', 'ohm'],
      'Heat and Thermodynamics': ['temperature', 'specific heat', 'latent heat', 'thermal', 'gas law'],
      'Modern Physics': ['radioactivity', 'half-life', 'photoelectric', 'nuclear', 'isotope'],
    },
  };

  JambTopicSuggestion? suggest({required String subject, required String questionText}) {
    final key = subject.trim().toLowerCase();
    final rules = _rules.entries.where((entry) => key == entry.key || key.contains(entry.key) || entry.key.contains(key)).toList();
    if (rules.isEmpty) return null;
    final text = ' ${questionText.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')} ';
    String? bestTopic;
    int bestScore = 0;
    int secondScore = 0;
    for (final topic in rules.first.value.entries) {
      final score = topic.value.where((term) => text.contains(' ${term.toLowerCase()} ') || text.contains(term.toLowerCase())).length;
      if (score > bestScore) {
        secondScore = bestScore;
        bestScore = score;
        bestTopic = topic.key;
      } else if (score > secondScore) {
        secondScore = score;
      }
    }
    // Require at least two matching signals, or one distinctive phrase.
    // Ties are intentionally unresolved to prevent confident mislabelling.
    if (bestTopic == null || bestScore == 0 || (bestScore == secondScore && secondScore > 0)) return null;
    return JambTopicSuggestion(bestTopic, matchedTerms: bestScore);
  }
}
