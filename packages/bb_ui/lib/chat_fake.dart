/// A scripted, in-memory backend for galleries and tests, with a
/// deterministic `ManualClock` and the mockups' quota scenario
/// (`quotaReconnectScript`).
library;

export 'chat_model/fake/clock.dart';
export 'chat_model/fake/context_scenario.dart';
export 'chat_model/fake/question_scenario.dart';
export 'chat_model/fake/quota_scenario.dart';
export 'chat_model/fake/scripted_backend.dart';
