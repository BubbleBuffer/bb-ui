# chat_model

Pure Dart (no Flutter, no runtime dependencies): the view models of an
agent chat, the `AgentBackend` port, a pure reducer that folds events into a
snapshot, typed command errors and a scripted fake backend. Its JSON shapes
are the Dart mirror of the SDK's layer 2 client contract. The kit speaks no
app's protocol: an app implements the port (`AgentBackendBase` leaves out what
it cannot do) or feeds a `LocalChat` with plain calls.

## Libraries

- `package:bb_ui/chat_model.dart`: models, items, events,
  snapshot, reducer, backend port, errors, `ChatFeed`.
- `package:bb_ui/chat_fake.dart`: `ScriptedBackend`, `ManualClock`,
  `SystemClock` and the "Quota bar flickers on reconnect" script.

## Snapshot plus events

`loadChat(id)` returns a `ChatSnapshot` up to sequence N;
`events(chat, after: N)` streams `KitEvent`s, each `{seq, chat, kind, at?, ...}`.
`reduce(snapshot, event)` returns the next snapshot:

- events for another chat and unknown kinds change nothing;
- durable events with `seq <= snapshot.seq` are dropped;
- transient events (`message.delta`, `thinking.delta`, `tool.output`,
  `job.output`) carry the last durable seq, are dropped when older than the
  snapshot, and apply by character `offset`, so a repeated fragment is
  appended once;
- `gap` marks the snapshot `stale`; the client reloads.

A completed message replaces its streamed item. `run.finished` closes
streaming items; running tool rows become cancelled, or done when the run
completed. Rewind and fork reach a client as a `gap` and a reload.

`ChatFeed` does the loop: load, subscribe, reload on `gap` (buffering events
that arrive meanwhile), and mark the snapshot stale when the stream ends.

## Models

Immutable classes with value equality (defined by their JSON) and
`toJson`/`fromJson`; sealed classes for variants (`TranscriptItem`,
`ActivityRow`, `KitEvent`, `KitError`). Markdown is an opaque string and
references are `KitRef` spans `{kind, id, label, start, end}`. Workspace
panes are not part of core.

- **Transcript items:** user, assistant, system, notice, activity group
  (thinking, tool and spawn rows), file edit, child result, compaction
  marker, child question, interrupted.
- **Panels:** approvals, questions, queue, plan, children, jobs, usage,
  workspace, run, context.
- **Status** is derived, never stored: `needsYou` (pending approval or
  question), then `running` (active run, quota wait included, or a running
  child; jobs do not count), then `failed` / `interrupted` / `done` from the
  last run, else `idle`.
- **Questions** are requests of 1 to 5 questions (see below).
- **Approvals** have `requestedAt` and no deadline. After a host restart they
  come back `expired` with reason `restart`, and the run `interrupted`, which
  offers `resume`.

## Context

`ChatSnapshot.context` is a `ContextView?`, the serving view of the model's
window, replaced whole by a `context.changed` event. Everything a host does
not record is `null` and left out of the JSON; a widget hides a null, never
shows zero.

- `ContextView {window?, applyCap, responseReserve?, blocks, pendingEpisodeIds}`
  with the sum getters `totalTokens`, `openingTokens`, `memoryTokens` and
  `liveTokens` (null when a block lacks its tokens).
- `ContextBlock {kind, label, tokens?, firstSeq?, lastSeq?, summaryId?}`;
  `ContextBlockKind` is `opening`, `memoryIndex` (the chapter index; `index`
  is taken by Dart's enum), `anchors`, `chapterSummary`, `episodeSummary`,
  `rawSuffix`.
- `ContextDetails` is what `loadContext` returns: `chapters`
  (`ContextChapter`), `episodes` (`ContextEpisode`), `summaries`
  (`ContextSummary`, text possibly empty until `loadSummary`) and `events`
  (`ContextEvent`), with lookups `chapter(id)`, `episode(id)`, `summary(id)`.
- `ContextEvent {id, kind, at, firstSeq, lastSeq, tokensBefore?, tokensAfter?,
  summaryId?, trigger?, triggerText?, inputBefore?, inputAfter?}`;
  `ContextEventKind` is `episodeWritten`, `chapterClosed`, `applied`;
  `ContextTrigger` is `pressure`, `emergency`, `sourceSize`, `subjectChange`,
  `manual`, `unknown` (an unrecognised wire value).
- `HistoryPage {firstSeq, lastSeq, messages}` of `HistoryMessage {seq, role,
  preview, tokens?}`, for the windowed history list.
- `CompactionItem {eventId?, state, episodesSummarized?, tokensBefore?,
  tokensAfter?, detail?}` is the marker in the transcript. `compaction.updated`
  updates the one item with that `itemId` in place, keeping its position and
  first time; `state` is `running`, `done` or `failed`.
- `InterruptedItem {at, reason?}` (event `interrupted.added`) is the line a
  run interrupted by a restart leaves; the `run.outcome` fallback stays only
  for snapshots without it.
- `Question.answeredAt` is set from `question.resolved`.

Port: `loadContext`, `loadHistoryRange(chatId, from, to)` and `loadSummary`,
all behind `KitCapability.context`.

## Child questions

A child agent can ask its parent a question. It is not the user's question:
the child is `WorkState.waitingForAnswer`, and the reducer keeps it out of
`needsYou`, the pending-question dock and any "waiting for you" count. The
`WorkState` values also include `idle` and `timedOut`; `WorkStateX.isEnded`
is true for done, failed, cancelled and timed out.

- `ChildQuestion {id, childId, text, options, askedAt, state, answer?,
  answeredAt?, answeredBy?}`; `state` is `pending`, `answered` or `cancelled`,
  `answeredBy` is `parent` or `user`.
- `ChildAgent.pendingQuestion` holds the open one; the transcript gets a
  `ChildQuestionItem {question, task}` with id `childq:<questionId>`, updated
  in place when answered or cancelled. `ChatSnapshot.pendingChildQuestions`
  lists the open ones.
- Events: `child.question.asked` (the child waits, a row is added) and
  `child.question.resolved` (`answer`, `answeredBy`, `at`; the child runs
  again). A child that ends cancels its open question. A second answer, or one
  for an unknown question, changes nothing. Progress cannot revive a waiting
  child.
- Port: `answerChildQuestion(chatId, childId, questionId, text)` behind
  `KitCapability.answerChildQuestion`. It is the user answering in the
  parent's place, recorded as `answeredBy: user`.

## Questions

A `Question` is one request from the agent: `{id, requestedAt, items, state,
answers?, reason?}`. It holds 1 to `maxQuestionItems` (5) `QuestionItem`s, and
the constructor (so `fromJson` too) throws `ArgumentError` for an empty or
longer list, or for a pick item with no options and no `allowOther`. Hosts
must split anything over 5 into several requests.

- `QuestionItem {id, header, text, kind, options, allowOther}`: `header` is
  the short tab label, `text` is markdown. `kind` is a `QuestionKind`:
  `pickOne` (one option, or typed Other text), `pickAny` (any number,
  including none, plus Other text) or `text` (a typed answer only; `options`
  is empty and `allowOther` is ignored). Kinds can vary within a request.
- `QuestionOption {label, description?}`.
- `QuestionAnswer {choices, text?, skipped}`: `choices` are option labels,
  `text` is the Other text or the answer to a `text` item, and `skipped`
  marks a declined item. For `pickOne`, at most one of `choices` and `text`
  is set.
- `Question.answers` maps item ids to answers once the request is answered.
  The port's `answerQuestion(chatId, questionId, answers)` takes the same map
  and every item gets an entry (a skipped item has `skipped: true`);
  the fake backend rejects a map with a missing item as `KitInvalid`.
- Events keep their shape: `question.asked` carries the `Question`;
  `question.resolved` carries `questionId`, `state` and `answers`.
- Like approvals, questions never expire on their own; `requestedAt` gives
  the age ("waiting 12m").

`mixedQuestionScript()` (in `chat_fake.dart`) ends a chat waiting on a request of
a pick-one item with descriptions and Other, a pick-any item and a text item.
The widgets are `QuestionPrompt` and `QuestionAnswerLines` in the chat library's
composer folder.

## Backend port

`ChatReader` supplies snapshots, events and capabilities to `ChatFeed` without
requiring commands. `AgentBackend` adds commands. `KitCapabilities` declares
supported operations; absent command capabilities fail with `KitUnsupported`.
`BackendConstraints` describes reference, question-answer and running follow-up
limits, with defaults preserving existing backend behavior.
Commands return futures and fail with a `KitError` subclass whose `message`
is safe to show: `KitUnsupported`, `KitNotFound`, `KitBusy`, `KitConflict`,
`KitInvalid`, `KitUnavailable`, `KitDenied`, `KitNeedsSetup`, `KitFailed`.
`KitNeedsSetup` means the backend cannot do this until something is configured (a model provider, say); its `message` is the backend's own text and says what, and a retry works after the setup.
Any `KitError` has `hostCode` and `hostData`, null unless the backend returned a typed error; `KitInvalid` and `KitFailed` can carry them.

Besides the reads, the port has `createChat`, `send` (starts a run or
queues), `steer`, `followup`, `sendQueuedNow`, `editQueued`, `removeQueued`,
`cancel`, `resume`, `decideApproval`, `answerQuestion`, `answerChildQuestion`, `rename`, `archive`,
`fork`, `rewind`, `cancelChild`, `cancelJob`, `undoEdit`, `listModels`,
`listProfiles`, `setModel`, `setProfile`, `listProviders` and
`setDefaultModel` (capabilities `providers` and `defaultModel`; a
`ProviderSetup` carries whether a key was found, never a key), and the context reads
`loadContext`, `loadHistoryRange`, `loadSummary`.

### Feeding a chat without a protocol

`LocalChat` is one chat the app feeds with plain calls: `appendText`,
`startTool`, `spawn`, `childAsks`, `finishChild`, `requestApproval`, `ask`,
`startJob`, `finishRun`. It runs them through the same reducer as every other
backend, so subagents, their questions and results, approvals and jobs stay in
step. `put`, `remove` and `update` change the data itself.

`spawn` returns the subagent's own `LocalChat`. Feeding it is optional: its
tools then show on the subagent's row in the parent, and `finishChild` ends its
run. `chat.child(id)` gives it back for a pane of its own, such as from
`onOpenChild`.

Each thing the person may do is an optional handler; without one its control is
left out or disabled. What a handler accepts is applied by the chat: a sent
message appears and starts a run, a decided approval closes, a stopped run ends.
A handler that throws a `KitError` changes nothing. Messages sent during a run
wait in the queue, which the chat keeps and sends on by itself.

`AgentBackendBase` is the base for a host with its own backend: everything
fails with `KitUnsupported` until it is overridden, so a host writes only what
it has. A host that already keeps whole snapshots also implements
`SnapshotReader`; `ChatFeed` then takes them as they are and asks for no events.

## Fake backend

`ScriptedBackend` plays `ChatScript`s (timed steps of event JSON) on a
`KitClock`, folds every event into its own state and answers commands with
the events a real backend would send. Sequence numbers are global, as in the
SDK's store. Steps `$disconnect` and `$reconnect` drop and restore delivery;
reconnecting sends a `gap`. `failNext` makes the next command fail;
`commands` records every call. With `ManualClock`, playback is stepped by
`advance` or `runAll` and is deterministic.

## Tests

- `test/chat_model/golden_test.dart` replays each `test/chat_model/fixtures/*.jsonl` and compares
  the snapshot with `<name>.json`. The format is a shared contract, written
  up in `test/chat_model/fixtures/README.md`, so the SDK's layer 2 can replay the same
  files. `UPDATE_GOLDENS=1 dart test test/chat_model/golden_test.dart` rewrites the expected files.
- `test/chat_model/question_test.dart`: the question model (every kind round-trips,
  0 and 6 items and an option-less pick item are rejected) and the mixed
  question scenario with `answerQuestion`.
- `test/chat_model/backend_test.dart`: the clock, the fake backend's commands and
  errors, and the quota scenario end to end through a reconnect, checking
  the final snapshot holds every element of the mockup.
- `test/chat_model/context_test.dart`: the context models, the marker updated in place,
  `interrupted.added`, `Question.answeredAt` and the three context reads.
- `test/chat_model/child_question_test.dart`: the child-question model, the reducer flow
  (a child question never makes the chat `needsYou`), `answerChildQuestion`
  and the quota scenario's two child questions.
- The quota scenario also carries the LCM history (two chapters, four
  episodes, one applied compaction, one ready summary, 48.6k of 128k with an
  84k cap), the compaction marker and the two child questions (one answered
  by the parent, one left pending).
