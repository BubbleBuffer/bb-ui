/// The BubbleBuffer agent kit's pure Dart core: view models, the
/// `AgentBackend` port, the event reducer (`reduce`) and `ChatFeed`.
///
/// No Flutter. Widgets in `chat.dart` and the hosts' backend adapters
/// build on this library; the scripted fake backend is in
/// `package:bb_ui/chat_fake.dart`.
library;

export 'chat_model/agent_backend_base.dart';
export 'chat_model/backend.dart';
export 'chat_model/context.dart';
export 'chat_model/events.dart';
export 'chat_model/feed.dart';
export 'chat_model/items.dart';
export 'chat_model/local_chat.dart';
export 'chat_model/models.dart' hide appendText;
export 'chat_model/providers.dart';
export 'chat_model/reducer.dart';
export 'chat_model/snapshot.dart';
export 'chat_model/value.dart' show Json, KitValue, JsonRead, jsonEquals;
