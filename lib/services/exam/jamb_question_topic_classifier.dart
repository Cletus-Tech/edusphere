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

  static const Map<String, String> _subjectAliases = {
    'english': 'use of english',
    'english language': 'use of english',
    'lit in english': 'literature in english',
    'literature': 'literature in english',
    'crs': 'christian religious studies',
    'christian religious knowledge': 'christian religious studies',
    'irs': 'islamic religious studies',
    'islamic religious knowledge': 'islamic religious studies',
    'agricultural science': 'agriculture',
    'history of nigeria': 'history',
    'igbo language': 'igbo',
    'yoruba language': 'yoruba',
    'hausa language': 'hausa',
    'food and nutrition': 'home economics',
    'visual arts': 'fine arts',
    'art': 'fine arts',
    'fine art': 'fine arts',
    'principles of accounts': 'accounting',
    'islamic studies': 'islamic religious studies',
    'computer science': 'computer studies',
    'phe': 'physical and health education',
    'physical education': 'physical and health education',
  };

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
    'economics': {
      'Demand and Supply': ['law of demand', 'law of supply', 'demand curve', 'supply curve', 'elasticity of demand', 'elasticity of supply'],
      'Production and Costs': ['factors of production', 'division of labour', 'economies of scale', 'marginal cost', 'total cost', 'opportunity cost'],
      'Market Structures': ['perfect competition', 'monopoly', 'oligopoly', 'monopolistic competition', 'market equilibrium'],
      'National Income': ['gross domestic product', 'gross national product', 'national income', 'per capita income', 'circular flow'],
      'Money and Inflation': ['money supply', 'inflation', 'deflation', 'purchasing power', 'central bank'],
      'Banking and Finance': ['commercial bank', 'credit creation', 'interest rate', 'monetary policy', 'capital market'],
      'Public Finance': ['public expenditure', 'taxation', 'government revenue', 'fiscal policy', 'budget deficit'],
      'International Trade': ['balance of payments', 'balance of trade', 'exchange rate', 'tariff', 'comparative advantage'],
      'Economic Development': ['economic growth', 'unemployment', 'poverty', 'industrialization', 'development planning'],
    },
    'government': {
      'Political Concepts and Principles': ['sovereignty', 'legitimacy', 'political culture', 'political socialization', 'rule of law'],
      'Constitution and Constitutionalism': ['constitution', 'constitutionalism', 'federalism', 'separation of powers', 'checks and balances'],
      'Institutions of Government': ['legislature', 'executive', 'judiciary', 'civil service', 'local government'],
      'Political Parties and Elections': ['political party', 'electoral system', 'election', 'voting', 'party system'],
      'Public Administration': ['public administration', 'bureaucracy', 'public corporation', 'local government reform'],
      'Nigerian Political Development': ['nationalism', 'colonial rule', 'military rule', 'first republic', 'independence'],
      'International Relations': ['foreign policy', 'united nations', 'ecowas', 'african union', 'diplomacy'],
    },
    'literature in english': {
      'Literary Terms and Devices': ['metaphor', 'simile', 'personification', 'irony', 'imagery', 'alliteration', 'symbolism'],
      'Poetry': ['stanza', 'rhyme scheme', 'rhythm', 'poetic persona', 'sonnet', 'enjambment', 'verse'],
      'Prose': ['protagonist', 'narrator', 'plot', 'setting', 'characterization', 'point of view', 'novel'],
      'Drama': ['soliloquy', 'monologue', 'stage direction', 'tragic hero', 'dramatic irony', 'act', 'scene'],
      'Literary Appreciation': ['theme', 'tone', 'mood', 'style', 'conflict', 'symbol', 'satire'],
    },
    'geography': {
      'Map Reading and Techniques': ['map scale', 'contour', 'bearing', 'latitude', 'longitude', 'grid reference', 'topographical map'],
      'Weather and Climate': ['rainfall', 'humidity', 'temperature', 'climate', 'wind system', 'pressure belt', 'monsoon'],
      'Landforms and Processes': ['erosion', 'weathering', 'deposition', 'volcano', 'earthquake', 'river valley', 'glaciation'],
      'Population and Settlement': ['population density', 'migration', 'urbanization', 'settlement pattern', 'population distribution'],
      'Economic Geography': ['agriculture', 'mineral resources', 'manufacturing', 'transportation', 'trade route', 'industrial location'],
      'Environmental Geography': ['desertification', 'deforestation', 'pollution', 'conservation', 'climate change'],
    },
    'commerce': {
      'Trade and Business': ['home trade', 'foreign trade', 'retail trade', 'wholesale trade', 'trade by barter', 'e-commerce'],
      'Business Organization': ['sole proprietorship', 'partnership', 'limited liability', 'cooperative society', 'joint stock'],
      'Marketing': ['marketing mix', 'advertising', 'market segmentation', 'branding', 'sales promotion'],
      'Banking and Finance': ['commercial bank', 'central bank', 'cheque', 'credit', 'capital market', 'stock exchange'],
      'Insurance': ['insurance premium', 'indemnity', 'insurable interest', 'reinsurance', 'risk pooling'],
      'Transport and Warehousing': ['warehousing', 'shipping', 'air transport', 'containerization', 'distribution channel'],
    },
    'accounting': {
      'Bookkeeping and Source Documents': ['source document', 'journal', 'cash book', 'petty cash', 'ledger'],
      'Trial Balance and Errors': ['trial balance', 'suspense account', 'error of omission', 'error of commission', 'rectification'],
      'Financial Statements': ['income statement', 'balance sheet', 'statement of financial position', 'depreciation', 'accrual'],
      'Partnership and Company Accounts': ['partnership appropriation', 'goodwill', 'share capital', 'dividend', 'debenture'],
      'Cost Accounting': ['marginal costing', 'break-even', 'fixed cost', 'variable cost', 'overhead'],
      'Public Sector Accounting': ['public fund', 'appropriation account', 'government accounting', 'budgetary control'],
    },
    'agriculture': {
      'Soil Science': ['soil profile', 'soil texture', 'soil fertility', 'soil erosion', 'soil pH', 'humus'],
      'Crop Production': ['crop rotation', 'planting distance', 'germination', 'photosynthesis', 'harvesting', 'nursery'],
      'Animal Production': ['ruminant', 'poultry', 'livestock', 'incubation', 'weaning', 'animal nutrition'],
      'Farm Management and Economics': ['farm records', 'farm budgeting', 'farm machinery', 'farm manager', 'agricultural credit'],
      'Agricultural Ecology': ['pest control', 'weed control', 'disease control', 'agroforestry', 'irrigation'],
      'Agricultural Extension': ['extension worker', 'extension services', 'demonstration method', 'farm settlement'],
    },
    'christian religious studies': {
      'Old Testament': ['creation', 'abraham', 'moses', 'exodus', 'ten commandments', 'covenant', 'prophet'],
      'Life and Teachings of Jesus': ['parable', 'miracle', 'sermon on the mount', 'beatitudes', 'crucifixion', 'resurrection'],
      'Acts and Early Church': ['pentecost', 'apostle', 'early church', 'paul', 'missionary journey', 'holy spirit'],
      'Christian Ethics': ['forgiveness', 'love your neighbour', 'humility', 'honesty', 'stewardship', 'christian living'],
    },
    'islamic religious studies': {
      'Quran and Hadith': ['quran', 'surah', 'hadith', 'sunnah', 'revelation', 'tajwid'],
      'Faith and Belief': ['tawhid', 'shirk', 'iman', 'angels', 'articles of faith', 'day of judgement'],
      'Worship and Practices': ['salah', 'zakat', 'sawm', 'hajj', 'ablution', 'wudu'],
      'Prophets and Messengers': ['prophet muhammad', 'ibrahim', 'musa', 'isa', 'messenger', 'hijrah'],
      'Islamic History and Ethics': ['caliphate', 'hijrah', 'ummah', 'justice', 'charity', 'islamic civilization'],
    },
    'history': {
      'Pre-colonial African History': ['benin kingdom', 'oyo empire', 'kanem bornu', 'trans-saharan trade', 'songhai empire', 'mali empire'],
      'Colonial Administration': ['indirect rule', 'amalgamation', 'colonial administration', 'legitimate trade', 'berlin conference'],
      'Nationalism and Independence': ['nationalist movement', 'independence', 'constitutional development', 'national council', 'self-government'],
      'Modern World History': ['first world war', 'second world war', 'cold war', 'league of nations', 'united nations'],
      'West African History': ['ashanti', 'ghana empire', 'mossi', 'fulani jihad', 'scramble for africa'],
    },
    'arabic': {
      'Arabic Grammar': ['nahw', 'sarf', 'noun', 'verb', 'subject and predicate', 'grammatical case'],
      'Arabic Comprehension': ['reading passage', 'comprehension', 'main idea', 'according to the text'],
      'Arabic Literature': ['qasidah', 'poetry', 'prose', 'rhetoric', 'classical literature'],
      'Translation and Vocabulary': ['translate into arabic', 'translate into english', 'synonym', 'antonym', 'vocabulary'],
    },
    'french': {
      'French Grammar': ['conjugation', 'conjuguez', 'adjective', 'pronoun', 'preposition', 'past tense', 'future tense'],
      'French Comprehension': ['texte', 'selon le texte', 'comprehension', 'auteur', 'passage'],
      'French Vocabulary': ['synonyme', 'contraire', 'vocabulaire', 'expression', 'signification'],
      'Translation and Communication': ['traduisez', 'traduction', 'dialogue', 'conversation', 'correspondance'],
    },
    'music': {
      'Music Theory and Notation': ['staff notation', 'treble clef', 'bass clef', 'time signature', 'key signature', 'note value'],
      'Rhythm and Melody': ['rhythm', 'melody', 'tempo', 'syncopation', 'scale', 'interval'],
      'Harmony and Musical Forms': ['harmony', 'chord', 'cadence', 'sonata', 'rondo', 'counterpoint'],
      'Musical Instruments': ['percussion', 'wind instrument', 'string instrument', 'brass instrument', 'woodwind'],
      'African and Nigerian Music': ['talking drum', 'highlife', 'juju music', 'traditional music', 'mbira'],
    },
    'fine arts': {
      'Drawing and Design': ['perspective drawing', 'still life', 'figure drawing', 'composition', 'design principles'],
      'Colour and Painting': ['colour wheel', 'primary colour', 'complementary colour', 'watercolour', 'pigment'],
      'Sculpture and Ceramics': ['sculpture', 'modelling', 'carving', 'casting', 'ceramics', 'kiln'],
      'Textiles and Crafts': ['tie and dye', 'batik', 'weaving', 'textile', 'mosaic', 'collage'],
      'Art History and Appreciation': ['art movement', 'renaissance', 'nok culture', 'ife art', 'benin art'],
    },
    'home economics': {
      'Nutrition and Food': ['balanced diet', 'nutrient', 'food preservation', 'meal planning', 'food hygiene'],
      'Clothing and Textiles': ['sewing machine', 'pattern drafting', 'textile fibre', 'garment construction', 'laundering'],
      'Family and Home Management': ['family resource', 'home management', 'consumer education', 'child development'],
      'Food Preparation': ['cooking method', 'baking', 'kitchen equipment', 'food contamination', 'menu planning'],
    },
    'yoruba': {
      'Yoruba Language and Grammar': ['oro ise', 'oro oruko', 'gbolohun', 'ede yoruba', 'ami ohun'],
      'Yoruba Oral Literature': ['owe yoruba', 'alo apamo', 'itan aroso', 'oriki', 'ewi'],
      'Yoruba Culture and Traditions': ['asa yoruba', 'ise ibile', 'eto igbeyawo', 'eto isinku'],
    },
    'igbo': {
      'Igbo Language and Grammar': ['aha', 'ngwaa', 'nkebi', 'asusu igbo', 'udaume'],
      'Igbo Oral Literature': ['ilu igbo', 'akuko ifo', 'ilu na atu', 'abu', 'uri'],
      'Igbo Culture and Traditions': ['omenala igbo', 'igba nkwu', 'ozo title', 'new yam festival'],
    },
    'hausa': {
      'Hausa Language and Grammar': ['nahawu hausa', 'suna', 'aikatau', 'jimla', 'haruffa'],
      'Hausa Oral Literature': ['karin magana', 'tatsuniya', 'wakokin baka', 'kacici-kacici'],
      'Hausa Culture and Traditions': ["al'ada hausa", "sana'a", 'bukukuwan gargajiya', 'auren gargajiya'],
    },
    'computer studies': {
      'Computer Fundamentals': ['computer generation', 'data processing', 'input device', 'output device', 'computer system'],
      'Hardware and Software': ['operating system', 'system software', 'application software', 'memory unit', 'storage device'],
      'Data Representation': ['binary number', 'number system', 'ascii', 'data representation', 'logic gate'],
      'Programming and Algorithms': ['algorithm', 'flowchart', 'programming language', 'pseudocode', 'debugging'],
      'Networks and Internet': ['computer network', 'topology', 'internet protocol', 'web browser', 'cybersecurity'],
      'Database and Information Systems': ['database', 'dbms', 'record', 'field', 'data integrity'],
    },
    'physical and health education': {
      'Physical Fitness and Training': ['physical fitness', 'endurance', 'flexibility', 'strength', 'warm up'],
      'Athletics and Sports': ['relay race', 'high jump', 'long jump', 'shot put', 'offside', 'football'],
      'Human Anatomy and Physiology': ['skeletal system', 'muscular system', 'circulatory system', 'respiratory system'],
      'Health Education and First Aid': ['first aid', 'communicable disease', 'personal hygiene', 'drug abuse', 'immunization'],
      'Recreation and Dance': ['recreation', 'folk dance', 'traditional dance', 'leisure activity'],
    },
  };

  JambTopicSuggestion? suggest({required String subject, required String questionText}) {
    final rawSubject = subject
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ');
    var key = rawSubject;
    final aliases = _subjectAliases.entries.toList()
      ..sort((a, b) => b.key.length.compareTo(a.key.length));
    for (final alias in aliases) {
      if (rawSubject.contains(alias.key)) {
        key = alias.value;
        break;
      }
    }
    final rules = _rules.entries
        .where((entry) => key == entry.key || key.contains(entry.key))
        .toList();
    if (rules.isEmpty) return null;

    final text = questionText
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    String? bestTopic;
    int bestScore = 0;
    int secondScore = 0;
    List<String> bestMatches = const [];

    for (final topic in rules.first.value.entries) {
      final matched = topic.value.where((term) {
        final normalized = term
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        return text.contains(normalized);
      }).toList();
      final score = matched.length;
      if (score > bestScore) {
        secondScore = bestScore;
        bestScore = score;
        bestTopic = topic.key;
        bestMatches = matched;
      } else if (score > secondScore) {
        secondScore = score;
      }
    }

    // Require two independent signals, or one distinctive multi-word phrase.
    // Ties and weak matches remain for administrator review.
    final hasDistinctivePhrase = bestMatches.any((term) => term.contains(' ') || term.length >= 12);
    if (bestTopic == null || bestScore == 0 ||
        (bestScore < 2 && !hasDistinctivePhrase) ||
        (bestScore == secondScore && secondScore > 0)) {
      return null;
    }
    return JambTopicSuggestion(bestTopic, matchedTerms: bestScore);
  }
}
