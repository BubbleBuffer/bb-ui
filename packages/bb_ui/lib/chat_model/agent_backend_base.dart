/// An [AgentBackend] that supports nothing until a subclass says so.
library;

import 'backend.dart';
import 'context.dart';
import 'models.dart';
import 'providers.dart';
import 'snapshot.dart';

/// The base for a host's own backend: every command and optional read fails
/// with [KitUnsupported], so a host writes only what it has.
///
/// Implement [capabilities], [loadChat] and [events], then override the
/// commands whose capabilities are declared. A command added to the port
/// later is unsupported here instead of breaking the host.
abstract mixin class AgentBackendBase implements AgentBackend {
  static Future<Never> _no(KitCapability capability) =>
      Future.error(KitUnsupported(capability));

  @override
  Future<ChatPage> listChats({String? cursor, String? query}) async =>
      ChatPage(chats: const []);

  @override
  Future<ContextDetails> loadContext(String chatId) =>
      _no(KitCapability.context);

  @override
  Future<HistoryPage> loadHistoryRange(
    String chatId,
    int firstSeq,
    int lastSeq,
  ) => _no(KitCapability.context);

  @override
  Future<ContextSummary> loadSummary(String chatId, String summaryId) =>
      _no(KitCapability.context);

  @override
  Future<ChatSummary> createChat({String? title, String? workspace}) =>
      _no(KitCapability.createChat);

  @override
  Future<SendResult> send(
    String chatId,
    String text, {
    List<KitRef> refs = const [],
  }) => _no(KitCapability.send);

  @override
  Future<String> steer(
    String chatId,
    String text, {
    List<KitRef> refs = const [],
  }) => _no(KitCapability.steer);

  @override
  Future<String> followup(
    String chatId,
    String text, {
    List<KitRef> refs = const [],
  }) => _no(KitCapability.send);

  @override
  Future<void> sendQueuedNow(String chatId, String inputId) =>
      _no(KitCapability.sendQueuedNow);

  @override
  Future<void> editQueued(String chatId, String inputId, String text) =>
      _no(KitCapability.queueEdit);

  @override
  Future<void> removeQueued(String chatId, String inputId) =>
      _no(KitCapability.queueEdit);

  @override
  Future<void> cancel(String chatId) => _no(KitCapability.cancel);

  @override
  Future<void> resume(String chatId) => _no(KitCapability.resume);

  @override
  Future<void> decideApproval(
    String chatId,
    String approvalId,
    ApprovalDecision decision,
  ) => _no(KitCapability.approve);

  @override
  Future<void> answerQuestion(
    String chatId,
    String questionId,
    Map<String, QuestionAnswer> answers,
  ) => _no(KitCapability.questions);

  @override
  Future<void> answerChildQuestion(
    String chatId,
    String childId,
    String questionId,
    String text,
  ) => _no(KitCapability.answerChildQuestion);

  @override
  Future<void> actOnPanel(
    String chatId,
    String panelId,
    String control,
    Object? value,
  ) => _no(KitCapability.panels);

  @override
  Future<void> rename(String chatId, String title) => _no(KitCapability.rename);

  @override
  Future<void> archive(String chatId, {bool archived = true}) =>
      _no(KitCapability.archive);

  @override
  Future<ChatSummary> fork(String chatId, {String? atItemId}) =>
      _no(KitCapability.fork);

  @override
  Future<void> rewind(String chatId, String toItemId) =>
      _no(KitCapability.rewind);

  @override
  Future<void> cancelChild(String chatId, String childId) =>
      _no(KitCapability.children);

  @override
  Future<void> cancelJob(String chatId, String jobId) =>
      _no(KitCapability.jobs);

  @override
  Future<void> undoEdit(String chatId, String editId) =>
      _no(KitCapability.editUndo);

  @override
  Future<List<KitChoice>> listModels() => _no(KitCapability.models);

  @override
  Future<List<KitChoice>> listProfiles() => _no(KitCapability.profiles);

  @override
  Future<ProviderSetup> listProviders() => _no(KitCapability.providers);

  @override
  Future<ProviderSetup> setDefaultModel(String modelId) =>
      _no(KitCapability.defaultModel);

  @override
  Future<void> setModel(String chatId, String modelId) =>
      _no(KitCapability.models);

  @override
  Future<void> setProfile(String chatId, String profileId) =>
      _no(KitCapability.profiles);
}
