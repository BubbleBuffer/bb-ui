// The workspace controller: holds a [WorkspaceLayout], applies its pure
// operations and notifies. Hosts keep one, listen to it to persist the
// layout (`toJson`) and give it back to [AgentWorkspace].

import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'workspace_model.dart';

class WorkspaceController extends ChangeNotifier {
  WorkspaceController([WorkspaceLayout layout = const WorkspaceLayout.empty()])
    : _layout = layout;

  /// Reads a controller from [WorkspaceLayout.toJson] output.
  factory WorkspaceController.fromJson(Map<String, Object?> json) =>
      WorkspaceController(WorkspaceLayout.fromJson(json));

  WorkspaceLayout _layout;
  bool? _shownRequest;
  int _shownRequestId = 0;

  WorkspaceLayout get layout => _layout;

  /// The last visibility requested by [show] or [hide], or null before either
  /// is called. `AgentWorkbench` listens and applies it.
  bool? get shownRequest => _shownRequest;

  /// Increases with each [show] or [hide], so a listener can tell a new
  /// request from a layout notification.
  int get shownRequestId => _shownRequestId;

  set layout(WorkspaceLayout value) {
    if (value == _layout) return;
    _layout = value;
    notifyListeners();
  }

  Map<String, Object?> toJson() => _layout.toJson();

  /// The layout as text, for a settings file.
  String encode() => jsonEncode(toJson());

  /// Replaces the layout with one written by [encode].
  void decode(String text) {
    layout = WorkspaceLayout.fromJson(
      (jsonDecode(text) as Map).cast<String, Object?>(),
    );
  }

  void addPane(String kind, {String? title, String? besideLeaf}) => layout =
      _layout.addPane(kind: kind, title: title, besideLeaf: besideLeaf);

  void addTab(String leafId, String kind, {String? title}) =>
      layout = _layout.addTab(leafId: leafId, kind: kind, title: title);

  void split(String leafId, DockSide side, String kind, {String? title}) =>
      layout = _layout.split(
        leafId: leafId,
        side: side,
        kind: kind,
        title: title,
      );

  void closeTab(String tabId) => layout = _layout.closeTab(tabId);

  void closeLeaf(String leafId) => layout = _layout.closeLeaf(leafId);

  void activate(String tabId) => layout = _layout.activate(tabId);

  /// Renames [tabId], marks it saved or unsaved, or both. Null fields keep
  /// their value; an unknown id does nothing.
  void updateTab(String tabId, {String? title, bool? unsaved}) =>
      layout = _layout.updateTab(tabId, title: title, unsaved: unsaved);

  /// Asks the attached workbench to show the workspace.
  void show() => _requestShown(true);

  /// Asks the attached workbench to hide the workspace.
  void hide() => _requestShown(false);

  void _requestShown(bool shown) {
    _shownRequest = shown;
    _shownRequestId++;
    notifyListeners();
  }

  void dock(String tabId, DockTarget target) =>
      layout = _layout.dock(tabId, target);

  void resize(String splitId, int index, double share) =>
      layout = _layout.resize(splitId, index, share);

  void evenSplit(String splitId, int index) =>
      layout = _layout.evenSplit(splitId, index);

  void collapse(String nodeId) => layout = _layout.collapse(nodeId);

  void restore(String nodeId) => layout = _layout.restore(nodeId);

  /// Opens the node behind an edge tab; [visible] holds the ids of the nodes
  /// on screen now (the geometry's `nodes`).
  void unfold(String nodeId, Set<String> visible) =>
      layout = _layout.unfold(nodeId, visible);

  void toggleCollapse(String nodeId) => layout = _layout.toggleCollapse(nodeId);

  void maximise(String leafId) => layout = _layout.maximise(leafId);

  void unmaximise() => layout = _layout.unmaximise();

  void toggleMaximise(String leafId) => layout = _layout.toggleMaximise(leafId);
}
