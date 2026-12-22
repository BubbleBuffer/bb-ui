// Shared fixtures of the workspace tests: the default tree of the mockup
// (browser on the left; terminal over the file preview on the right).

import 'package:bb_ui/bb_ui.dart' show Ico;
import 'package:bb_ui/chat.dart';

const kinds = [
  WorkspaceKind(id: 'browser', label: 'Browser', icon: Ico.globe),
  WorkspaceKind(id: 'terminal', label: 'Terminal', icon: Ico.terminal),
  WorkspaceKind(id: 'file', label: 'File', icon: Ico.fileCode),
  WorkspaceKind(id: 'activity', label: 'Activity', icon: Ico.activity),
];

WorkspaceLayout sampleLayout() => WorkspaceLayout(
  root: WorkspaceSplit(
    id: 'root',
    axis: SplitAxis.row,
    children: [
      WorkspaceLeaf(
        id: 'b',
        tabs: const [WorkspaceTab(id: 'browser', kind: 'browser')],
      ),
      WorkspaceSplit(
        id: 'right',
        axis: SplitAxis.column,
        weights: const [1.15, 0.85],
        children: [
          WorkspaceLeaf(
            id: 't',
            tabs: const [WorkspaceTab(id: 'terminal', kind: 'terminal')],
          ),
          WorkspaceLeaf(
            id: 'f',
            tabs: const [WorkspaceTab(id: 'file', kind: 'file')],
          ),
        ],
      ),
    ],
  ),
  front: 'browser',
);

/// The ids of the tabs of every leaf, in tree order, one string per leaf.
List<String> shape(WorkspaceLayout l) => [
  for (final leaf in l.leaves) leaf.tabs.map((t) => t.id).join('+'),
];
