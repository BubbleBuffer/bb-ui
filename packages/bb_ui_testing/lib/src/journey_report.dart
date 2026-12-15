import 'package:flutter_test/flutter_test.dart';

import 'journey_model.dart';

export 'journey_model.dart' show JourneyCounts, JourneyRecord, JourneyReport;

/// Enforces maxima from `{"goals":{"goal name":{"total":4,"taps":2}}}`.
///
/// Every reported goal needs a budget; omitted count fields are unconstrained.
/// Failures and empty reports cannot pass or update budgets. Repeated goal runs
/// are checked independently; updating stores their maximum for each count.
/// Updating is explicit via [update] or `BB_UI_UPDATE_BUDGETS=1` / `true`.
void checkBudgets(
  JourneyReport report,
  String budgetFile, {
  bool update = false,
}) {
  try {
    enforceBudgets(report, budgetFile, update: update);
  } on JourneyBudgetException catch (error) {
    throw TestFailure(error.message);
  }
}
