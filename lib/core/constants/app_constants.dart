class AppConstants {
  AppConstants._();

  static const String appName = 'Lenora';
  static const String ownerBrand = 'Cletus Tech';
  static const String appTagline = 'Learn. Grow. Achieve.';
  static const String welcomeTagline = 'Learn. Grow. Achieve.';
  static const String welcomeSubtitle = 'A smarter space for learning and academic growth';

  // Supabase document collection names — centralized here so every service and
  // future feature (CBT, Community, Marketplace, Scholarships, etc.)
  // references the same source of truth instead of hardcoding strings.
  // Stage 1 (kept for backward compatibility — do not rename, several
  // Stage 1 screens/services already reference these):
  static const String usersCollection = 'users';
  static const String coursesCollection = 'courses';
  static const String categoriesCollection = 'categories';
  static const String postsCollection = 'posts'; // Community
  static const String aiConversationsCollection = 'ai_conversations';
  static const String marketplaceCollection = 'marketplace'; // future
  static const String scholarshipsCollection = 'scholarships'; // future

  // ---------------------------------------------------------------------
  // Stage 1.2 — Backend Architecture & Database Design
  //
  // Every collection Lenora will need across its planned modules
  // (Universities, Polytechnics, Colleges of Education, Secondary Schools,
  // JAMB/WAEC/NECO/Post-UTME, Professional Certifications, AI Tutor,
  // Community, Marketplace, Scholarships) is declared here up front so
  // no future stage has to restructure the database. Screens/repositories
  // must always reference these constants — never a raw string literal.
  // ---------------------------------------------------------------------

  // Identity & structure
  static const String institutionsCollection = 'institutions';
  static const String facultiesCollection = 'faculties';
  static const String departmentsCollection = 'departments';
  static const String levelsCollection = 'levels';
  static const String semestersCollection = 'semesters';
  static const String subjectsCollection = 'subjects';
  // Stage CBT-Refactor Phase 5 — one doc per categoryId (same string
  // SubjectRepository.watchByCategory uses), holds the compulsory
  // subject + required subject count for that category's combination
  // rule.
  static const String combinationRulesCollection = 'combination_rules';

  // Learning
  static const String learningContentCollection = 'learning_content';
  static const String examsCollection = 'exams';
  static const String questionsCollection = 'questions';
  static const String questionTaxonomyCollection = 'question_taxonomy';
  // Stage 4.8A — CBT Engine Core.
  static const String examSessionsCollection = 'exam_sessions';
  static const String examAttemptsCollection = 'exam_attempts';

  // Stage 3.5 — Learning Materials Module: the official learning-content
  // system going forward. `learningContentCollection` above (Stage 1's
  // notes/assignments/timetables collection) is now DEPRECATED — see
  // `LearningContentModel`'s doc comment and
  // `docs/STAGE_3.5_LEARNING_MATERIALS_CHANGELOG.md` for the migration
  // path. It is kept read-only, never written to by new code, so
  // existing links/data don't 404 mid-migration.
  static const String learningMaterialsCollection = 'learning_materials';

  // Community
  static const String communitiesCollection = 'communities';
  static const String commentsCollection = 'comments';
  static const String reactionsCollection = 'reactions';
  static const String bookmarksCollection = 'bookmarks';

  // Engagement
  static const String notificationsCollection = 'notifications';
  static const String achievementsCollection = 'achievements';
  static const String badgesCollection = 'badges';
  static const String leaderboardCollection = 'leaderboard';

  // AI, moderation, insight
  static const String aiHistoryCollection = 'ai_history';
  static const String reportsCollection = 'reports';
  static const String analyticsCollection = 'analytics';

  // Remote configuration (Lenora Control Center)
  static const String settingsCollection = 'settings';
  static const String bannersCollection = 'banners';
  static const String featureFlagsCollection = 'feature_flags';

  // Stage 1.3 — Contact Center & Payment Center
  static const String contactsCollection = 'contacts';
  static const String paymentMethodsCollection = 'payment_methods';

  // Well-known singleton documents inside `settings`.
  static const String brandingSettingsDoc = 'branding';
  static const String dashboardSettingsDoc = 'dashboard';
  static const String appSettingsDoc = 'app_config';
  static const String uploadSettingsDoc = 'uploads';
  // Stage CBT-3 — CBT Control Center. Global (not per-exam) CBT
  // configuration: practice/mock availability, free/trial/premium
  // attempt-limit defaults. Per-exam config (attemptLimit, isPremium,
  // availableFrom/Until, supportedModes, etc.) already lives on
  // ExamModel and stays there — this doc only holds settings that
  // apply across exams, the same "settings/<name> singleton" pattern
  // as branding/dashboard/app_config/uploads above.
  static const String cbtSettingsDoc = 'cbt';

  // Stage 6.3 — Creator Profile ("About the Owner") module. Named
  // `creator_achievements`, not `achievements` — that collection
  // already exists for student gamification (AchievementModel /
  // AchievementRepository) and reusing it here would mix two
  // unrelated document shapes together.
  static const String creatorProfileCollection = 'creator_profile';
  static const String creatorProfileDoc = 'main';
  static const String creatorSkillsCollection = 'creator_skills';
  static const String creatorAchievementsCollection = 'creator_achievements';
  static const String creatorDocumentsCollection = 'creator_documents';
  static const String creatorProjectsCollection = 'creator_projects';

  // Stage 1.3 — Upload Engine history
  static const String uploadHistoryCollection = 'upload_history';

  // Stage 3.6.1 — Admin Productivity Pack: audit trail
  static const String auditLogsCollection = 'audit_logs';

  // Timing
  static const Duration splashDuration = Duration(milliseconds: 2200);
  static const Duration transitionDuration = Duration(milliseconds: 300);

  // Spacing scale — use these instead of magic numbers
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;
}
