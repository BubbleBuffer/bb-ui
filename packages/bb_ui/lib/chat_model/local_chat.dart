/// A chat the app feeds directly, without a protocol.
library;

import 'dart:async';

import 'agent_backend_base.dart';
import 'backend.dart';
import 'events.dart';
import 'items.dart';
import 'models.dart';
import 'reducer.dart';
import 'snapshot.dart';

/// One chat the app feeds with plain calls. The app passes a handler for each
/// thing the person may do and says what its agent does; the chat keeps the
/// messages, tools, subagents, approvals, questions, jobs and the queue in
/// step with each other.
///
/// ```dart
/// final chat = LocalChat(
///   onSend: (text, refs) => agent.ask(text),
///   onStop: agent.stop,
///   onApproval: (id, decision) => agent.decide(id, decision),
/// );
/// agent.onText = chat.appendText;
/// agent.onTool = (t) => chat.startTool(t.id, t.name);
/// agent.onSpawn = (c) => chat.spawn(c.id, task: c.task);
/// agent.onChildDone = (c) => chat.finishChild(c.id, result: c.text);
/// agent.onDone = chat.finishRun;
///
/// AgentChatPane(backend: chat, chatId: chat.id)
/// ```
///
/// A handler that is not given leaves its control out or disabled. What a
/// handler accepts is applied by itself: a sent message appears and starts a
/// run, a decided approval closes. A handler that throws a [KitError] changes
/// nothing, and its message shows above the composer. A handler's future says
/// that the action was accepted, not that the agent finished.
///
/// For anything without a call of its own, change the data with [put],
/// [remove] and [update]. A host with several chats, forks or a protocol of
/// its own builds on [AgentBackendBase] instead.
class LocalChat with AgentBackendBase implements SnapshotReader {
  /// Creates a chat showing [items].
  LocalChat({
    this.id = 'chat',
    String title = '',
    List<TranscriptItem> items = const [],
    this.onSend,
    this.onSteer,
    this.onStop,
    this.onApproval,
    this.onAnswer,
    this.onChildAnswer,
    this.onPanel,
    this.onCancelChild,
    this.onCancelJob,
  }) : _snapshot = ChatSnapshot(chatId: id, title: title, items: items);

  /// The chat's id.
  final String id;

  /// The person sent a message and no run is active. A message sent during a
  /// run waits in the queue and comes here when the run completes.
  final FutureOr<void> Function(String text, List<KitRef> refs)? onSend;

  /// The person sent a message into the active run.
  final FutureOr<void> Function(String text, List<KitRef> refs)? onSteer;

  /// The person pressed Stop.
  final FutureOr<void> Function()? onStop;

  /// The person decided the approval with this id.
  final FutureOr<void> Function(String approvalId, ApprovalDecision decision)?
  onApproval;

  /// The person answered the question with this id.
  final FutureOr<void> Function(
    String questionId,
    Map<String, QuestionAnswer> answers,
  )?
  onAnswer;

  /// The person answered a subagent's question themselves.
  final FutureOr<void> Function(String childId, String questionId, String text)?
  onChildAnswer;

  /// The person used a control in a panel.
  final FutureOr<void> Function(String panelId, String control, Object? value)?
  onPanel;

  /// The person cancelled a subagent.
  final FutureOr<void> Function(String childId)? onCancelChild;

  /// The person cancelled a background job.
  final FutureOr<void> Function(String jobId)? onCancelJob;

  final _changes = StreamController<ChatSnapshot>.broadcast(sync: true);
  ChatSnapshot _snapshot;
  int _ids = 0;

  // The message and thinking row that text is still added to.
  String? _text, _thinking;

  final _childChats = <String, LocalChat>{};

  /// Everything the chat shows now.
  ChatSnapshot get snapshot => _snapshot;

  /// Whether a run is active.
  bool get running => _snapshot.run?.isActive ?? false;

  String _newId(String kind) {
    String next;
    do {
      next = '$kind-${++_ids}';
    } while (_snapshot.item(next) != null);
    return next;
  }

  int get _seq => _snapshot.seq + 1;
  DateTime get _now => DateTime.now().toUtc();

  void _apply(KitEvent event) {
    final next = reduce(_snapshot, event);
    if (!identical(next, _snapshot)) _set(next);
  }

  void _set(ChatSnapshot next) {
    final before = _snapshot;
    _snapshot = next;
    if (!_changes.isClosed) _changes.add(next);
    if (identical(before.children, next.children)) return;
    final open = {
      for (final c in before.children)
        if (!c.state.isEnded) c.id,
    };
    for (final c in next.children) {
      if (c.state.isEnded && open.contains(c.id)) _childChats[c.id]?._end(c);
    }
  }

  // ------------------------------------------------------------ plain data

  /// Replaces what the chat shows, such as
  /// `chat.update((s) => s.copyWith(plan: plan))`.
  void update(ChatSnapshot Function(ChatSnapshot current) change) {
    final next = change(_snapshot);
    if (next.chatId != id) {
      throw ArgumentError.value(next.chatId, 'chatId', 'is not "$id"');
    }
    _set(next);
  }

  /// Adds [item] at the end, or replaces the item with the same id.
  void put(TranscriptItem item) => update((s) {
    final items = [...s.items];
    final at = items.indexWhere((i) => i.id == item.id);
    at < 0 ? items.add(item) : items[at] = item;
    return s.copyWith(items: items);
  });

  /// Removes the item with [itemId], if there is one.
  void remove(String itemId) => update(
    (s) => s.copyWith(
      items: [
        for (final i in s.items)
          if (i.id != itemId) i,
      ],
    ),
  );

  // ------------------------------------------------------------------- run

  /// Starts a run, if none is active. A sent message does this by itself.
  void startRun({String? model}) {
    if (running) return;
    _apply(
      RunStarted(
        seq: _seq,
        chat: id,
        at: _now,
        runId: _newId('run'),
        model: model,
      ),
    );
  }

  /// Ends the active run and closes the text and tools still open in it. After
  /// a completed run the first queued message is sent.
  void finishRun({RunOutcome outcome = RunOutcome.completed, String? error}) {
    final run = _snapshot.run;
    if (run == null || !run.isActive) return;
    _closeText();
    _apply(
      RunFinished(
        seq: _seq,
        chat: id,
        at: _now,
        runId: run.id,
        outcome: outcome,
        error: error,
      ),
    );
    if (outcome == RunOutcome.completed && _snapshot.queue.isNotEmpty) {
      scheduleMicrotask(_sendNext);
    }
  }

  // ------------------------------------------------------------------ text

  /// Adds [text] to the agent's answer. It starts a new message after a tool,
  /// a subagent or anything else that came in between.
  void appendText(String text) {
    final last = _snapshot.items.isEmpty ? null : _snapshot.items.last;
    final open = last is AssistantMessage && last.id == _text ? last : null;
    if (open == null) _closeText();
    _apply(
      MessageDelta(
        seq: _seq,
        chat: id,
        at: _now,
        itemId: _text ??= _newId('text'),
        offset: open?.markdown.length ?? 0,
        text: text,
      ),
    );
  }

  /// Adds [text] to what the agent is thinking.
  void appendThinking(String text) {
    final row = _thinking;
    var length = 0;
    if (row == null) {
      _closeText();
    } else {
      for (final item in _snapshot.items.whereType<ActivityGroup>()) {
        for (final r in item.rows.whereType<ThinkingRow>()) {
          if (r.id == row) length = r.text?.length ?? 0;
        }
      }
    }
    _apply(
      ThinkingDelta(
        seq: _seq,
        chat: id,
        at: _now,
        rowId: _thinking ??= _newId('thinking'),
        offset: length,
        text: text,
      ),
    );
  }

  /// Ends the open message and thinking row, so the next text starts anew.
  void _closeText() {
    final text = _text, thinking = _thinking;
    _text = _thinking = null;
    if (thinking != null) {
      _apply(ThinkingFinished(seq: _seq, chat: id, at: _now, rowId: thinking));
    }
    final message = text == null ? null : _snapshot.item(text);
    if (message is AssistantMessage && message.streaming) {
      _apply(
        AssistantMessageCompleted(
          seq: _seq,
          chat: id,
          at: _now,
          itemId: message.id,
          markdown: message.markdown,
        ),
      );
    }
  }

  /// Adds a note from the app, such as a warning, to the transcript.
  void addNotice(String text, {NoticeTone tone = NoticeTone.info}) {
    _closeText();
    _apply(
      NoticeAdded(
        seq: _seq,
        chat: id,
        at: _now,
        itemId: _newId('notice'),
        text: text,
        tone: tone,
      ),
    );
  }

  // ----------------------------------------------------------------- tools

  /// The agent started a tool call.
  void startTool(
    String callId,
    String name, {
    ToolKind kind = ToolKind.other,
    String? target,
    String? arguments,
  }) {
    _closeText();
    _apply(
      ToolStarted(
        seq: _seq,
        chat: id,
        at: _now,
        callId: callId,
        name: name,
        toolKind: kind,
        target: target,
        arguments: arguments,
      ),
    );
  }

  /// The tool call ended.
  void finishTool(
    String callId, {
    String? output,
    int? exitCode,
    WorkState state = WorkState.done,
  }) => _apply(
    ToolFinished(
      seq: _seq,
      chat: id,
      at: _now,
      callId: callId,
      state: state,
      output: output == null ? null : ToolOutput(text: output),
      exitCode: exitCode,
    ),
  );

  // ------------------------------------------------------------- subagents

  /// The agent started a subagent. Returns the subagent's own chat, which
  /// opens with [task]: feed it like this one to show the subagent's work, or
  /// leave it alone. The tools it runs show on the subagent's row here, and
  /// [finishChild] ends its run.
  ///
  /// Its Stop calls [onCancelChild]. For more, such as writing to the
  /// subagent, pass a [chat] with handlers of its own and the id [childId].
  LocalChat spawn(String childId, {required String task, LocalChat? chat}) {
    if (chat != null && chat.id != childId) {
      throw ArgumentError.value(chat.id, 'chat.id', 'is not "$childId"');
    }
    final known = _childChats[childId];
    if (known != null) return known;
    _closeText();
    _apply(
      ChildSpawned(seq: _seq, chat: id, at: _now, childId: childId, task: task),
    );
    final child = _childChats[childId] =
        chat ??
        LocalChat(
          id: childId,
          title: task,
          onStop: onCancelChild == null ? null : () => cancelChild(id, childId),
        );
    child.update((s) => s.copyWith(parentId: id));
    if (child._snapshot.items.isEmpty) child._addMessage(task, const []);
    child.startRun();
    (int, String?)? shown;
    child._changes.stream.listen((s) {
      final tools = [
        for (final g in s.items.whereType<ActivityGroup>())
          ...g.rows.whereType<ToolRow>(),
      ];
      final now = tools
          .where((r) => r.state == WorkState.running)
          .map((r) => [r.name, ?r.target].join(' '))
          .lastOrNull;
      if (tools.isEmpty || shown == (tools.length, now)) return;
      shown = (tools.length, now);
      updateChild(childId, activity: now, toolCalls: tools.length);
    });
    return child;
  }

  /// The chat of the subagent [childId], to show in a pane of its own:
  /// `AgentChatPane(backend: chat.child(id)!, chatId: id)`.
  LocalChat? child(String childId) => _childChats[childId];

  /// Ends this subagent's run the way its parent recorded it.
  void _end(ChildAgent as) {
    if (!running) return;
    final result = as.result;
    if (result != null && _snapshot.items.lastOrNull is! AssistantMessage) {
      appendText(result);
    }
    finishRun(
      outcome: switch (as.state) {
        WorkState.done => RunOutcome.completed,
        WorkState.cancelled => RunOutcome.cancelled,
        _ => RunOutcome.failed,
      },
    );
  }

  /// What the subagent is doing now.
  void updateChild(String childId, {String? activity, int? toolCalls}) =>
      _apply(
        ChildProgress(
          seq: _seq,
          chat: id,
          at: _now,
          childId: childId,
          activity: activity,
          toolCalls: toolCalls,
        ),
      );

  /// The subagent waits for the answer to [text].
  void childAsks(
    String childId,
    String questionId,
    String text, {
    List<String> options = const [],
  }) {
    _closeText();
    _apply(
      ChildQuestionAsked(
        seq: _seq,
        chat: id,
        at: _now,
        question: ChildQuestion(
          id: questionId,
          childId: childId,
          text: text,
          options: options,
          askedAt: _now,
        ),
      ),
    );
  }

  /// The subagent got its answer from the agent. An answer from the person
  /// ([onChildAnswer]) is recorded by itself.
  void childAnswered(String childId, String questionId, String text) =>
      _childAnswered(childId, questionId, text, AnsweredBy.parent);

  void _childAnswered(
    String childId,
    String questionId,
    String text,
    AnsweredBy by,
  ) => _apply(
    ChildQuestionResolved(
      seq: _seq,
      chat: id,
      at: _now,
      childId: childId,
      questionId: questionId,
      answer: text,
      answeredBy: by,
    ),
  );

  /// The subagent ended, with what it returned.
  void finishChild(
    String childId, {
    String? result,
    WorkState state = WorkState.done,
  }) {
    _closeText();
    _apply(
      ChildFinished(
        seq: _seq,
        chat: id,
        at: _now,
        childId: childId,
        state: state,
        result: result,
      ),
    );
  }

  // ------------------------------------------------ approvals and questions

  /// The agent needs the person's approval.
  void requestApproval(Approval approval) => _apply(
    ApprovalRequested(seq: _seq, chat: id, at: _now, approval: approval),
  );

  /// The agent asks the person something.
  void ask(Question question) =>
      _apply(QuestionAsked(seq: _seq, chat: id, at: _now, question: question));

  // ------------------------------------------------------------------ jobs

  /// A background job started.
  void startJob(String jobId, String command) => _apply(
    JobStarted(seq: _seq, chat: id, at: _now, jobId: jobId, command: command),
  );

  /// The background job ended.
  void finishJob(
    String jobId, {
    int? exitCode,
    String? output,
    JobState state = JobState.exited,
  }) => _apply(
    JobExited(
      seq: _seq,
      chat: id,
      at: _now,
      jobId: jobId,
      state: state,
      exitCode: exitCode,
      output: output == null ? null : ToolOutput(text: output),
    ),
  );

  /// Ends the updates of the chat and its subagents' chats.
  Future<void> close() async {
    for (final child in _childChats.values) {
      await child.close();
    }
    await _changes.close();
  }

  // --------------------------------------------------------------- reading

  @override
  late final KitCapabilities capabilities = KitCapabilities([
    if (onSend != null) ...[KitCapability.send, KitCapability.queueEdit],
    if (onSteer != null) ...[KitCapability.steer, KitCapability.sendQueuedNow],
    if (onStop != null) KitCapability.cancel,
    if (onApproval != null) KitCapability.approve,
    if (onAnswer != null) KitCapability.questions,
    if (onChildAnswer != null) KitCapability.answerChildQuestion,
    if (onPanel != null) KitCapability.panels,
    if (onCancelChild != null) KitCapability.children,
    if (onCancelJob != null) KitCapability.jobs,
    KitCapability.plan,
    KitCapability.reasoningText,
    KitCapability.usage,
  ]);

  @override
  Future<ChatPage> listChats({String? cursor, String? query}) async =>
      ChatPage(chats: [ChatSummary.of(_snapshot)]);

  @override
  Future<ChatSnapshot> loadChat(String chatId) async => _of(chatId);

  @override
  Stream<ChatSnapshot> snapshots(String chatId) => Stream.multi((out) {
    out.add(_of(chatId));
    final sub = _changes.stream.listen(out.add, onDone: out.close);
    out.onCancel = sub.cancel;
  });

  /// Never used by the kit: a [SnapshotReader] sends whole snapshots.
  @override
  Stream<KitEvent> events(String chatId, {required int after}) =>
      const Stream.empty();

  ChatSnapshot _of(String chatId) =>
      chatId == id ? _snapshot : throw const KitNotFound();

  // ------------------------------------------------- what the person does

  @override
  Future<SendResult> send(
    String chatId,
    String text, {
    List<KitRef> refs = const [],
  }) async {
    if (onSend == null) return super.send(chatId, text, refs: refs);
    if (running) {
      final input = QueuedInput(
        id: _newId('input'),
        text: text,
        queuedAt: _now,
        refs: refs,
      );
      _apply(QueueAdded(seq: _seq, chat: id, at: _now, input: input));
      return SendResult(delivery: SendDelivery.queued, inputId: input.id);
    }
    await _deliver(text, refs);
    return SendResult(delivery: SendDelivery.started, runId: _snapshot.run?.id);
  }

  /// Shows the message, starts the run and hands it to [onSend]; takes both
  /// back when that fails.
  Future<void> _deliver(String text, List<KitRef> refs) async {
    final item = _addMessage(text, refs);
    startRun();
    try {
      await onSend!(text, refs);
    } catch (_) {
      remove(item);
      finishRun(outcome: RunOutcome.cancelled);
      rethrow;
    }
  }

  String _addMessage(String text, List<KitRef> refs) {
    _closeText();
    final item = _newId('user');
    _apply(
      UserMessageAdded(
        seq: _seq,
        chat: id,
        at: _now,
        itemId: item,
        text: text,
        refs: refs,
      ),
    );
    return item;
  }

  Future<void> _sendNext() async {
    if (running || _snapshot.queue.isEmpty || _changes.isClosed) return;
    final input = _snapshot.queue.first;
    _dropQueued(input.id);
    try {
      await _deliver(input.text, input.refs);
    } catch (error) {
      update((s) => s.copyWith(queue: [input, ...s.queue]));
      addNotice(
        error is KitError ? error.message : 'The message could not be sent.',
        tone: NoticeTone.danger,
      );
    }
  }

  void _dropQueued(String inputId) =>
      _apply(QueueRemoved(seq: _seq, chat: id, at: _now, inputId: inputId));

  @override
  Future<String> followup(
    String chatId,
    String text, {
    List<KitRef> refs = const [],
  }) async => (await send(chatId, text, refs: refs)).inputId ?? '';

  @override
  Future<String> steer(
    String chatId,
    String text, {
    List<KitRef> refs = const [],
  }) async {
    if (onSteer == null) return super.steer(chatId, text, refs: refs);
    if (!running) return followup(chatId, text, refs: refs);
    await onSteer!(text, refs);
    return _addMessage(text, refs);
  }

  @override
  Future<void> sendQueuedNow(String chatId, String inputId) async {
    if (onSteer == null) return super.sendQueuedNow(chatId, inputId);
    final input = _snapshot.queue.where((q) => q.id == inputId).firstOrNull;
    if (input == null) throw const KitNotFound();
    if (running) {
      await steer(chatId, input.text, refs: input.refs);
    } else {
      await _deliver(input.text, input.refs);
    }
    _dropQueued(inputId);
  }

  @override
  Future<void> editQueued(String chatId, String inputId, String text) async =>
      _apply(
        QueueEdited(
          seq: _seq,
          chat: id,
          at: _now,
          inputId: inputId,
          text: text,
        ),
      );

  @override
  Future<void> removeQueued(String chatId, String inputId) async =>
      _dropQueued(inputId);

  @override
  Future<void> cancel(String chatId) async {
    if (onStop == null) return super.cancel(chatId);
    final run = _snapshot.run?.id;
    await onStop!();
    // Not a run that started while the handler worked.
    if (_snapshot.run?.id == run) finishRun(outcome: RunOutcome.cancelled);
  }

  @override
  Future<void> decideApproval(
    String chatId,
    String approvalId,
    ApprovalDecision decision,
  ) async {
    if (onApproval == null) {
      return super.decideApproval(chatId, approvalId, decision);
    }
    await onApproval!(approvalId, decision);
    _apply(
      ApprovalResolved(
        seq: _seq,
        chat: id,
        at: _now,
        approvalId: approvalId,
        state: switch (decision.choice) {
          ApprovalChoice.approve => ApprovalState.approved,
          ApprovalChoice.approveForSession => ApprovalState.approvedForSession,
          ApprovalChoice.deny => ApprovalState.denied,
        },
        reason: decision.reason,
      ),
    );
  }

  @override
  Future<void> answerQuestion(
    String chatId,
    String questionId,
    Map<String, QuestionAnswer> answers,
  ) async {
    if (onAnswer == null) {
      return super.answerQuestion(chatId, questionId, answers);
    }
    await onAnswer!(questionId, answers);
    _apply(
      QuestionResolved(
        seq: _seq,
        chat: id,
        at: _now,
        questionId: questionId,
        answers: answers,
      ),
    );
  }

  @override
  Future<void> answerChildQuestion(
    String chatId,
    String childId,
    String questionId,
    String text,
  ) async {
    if (onChildAnswer == null) {
      return super.answerChildQuestion(chatId, childId, questionId, text);
    }
    await onChildAnswer!(childId, questionId, text);
    _childAnswered(childId, questionId, text, AnsweredBy.user);
  }

  @override
  Future<void> actOnPanel(
    String chatId,
    String panelId,
    String control,
    Object? value,
  ) async => onPanel == null
      ? super.actOnPanel(chatId, panelId, control, value)
      : onPanel!(panelId, control, value);

  @override
  Future<void> cancelChild(String chatId, String childId) async {
    if (onCancelChild == null) return super.cancelChild(chatId, childId);
    await onCancelChild!(childId);
    finishChild(childId, state: WorkState.cancelled);
  }

  @override
  Future<void> cancelJob(String chatId, String jobId) async {
    if (onCancelJob == null) return super.cancelJob(chatId, jobId);
    await onCancelJob!(jobId);
    finishJob(jobId, state: JobState.cancelled);
  }
}
