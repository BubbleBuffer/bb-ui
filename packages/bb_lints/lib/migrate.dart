/// The bulk rewrite behind `dart run bb_lints:migrate`.
library;

export 'src/migrate.dart'
    show MigrateOptions, applyEdits, migrate, roleFor, weightFor;
export 'src/migrate_controls.dart' show AccentNames;
export 'src/migrate_imports.dart' show migrateImports;
export 'src/migrate_intents.dart' show collectIntentEdits;
