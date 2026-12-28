import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/surface.dart';
import 'package:flutter/widgets.dart';

import '../catalog_model.dart';
import '../catalog_tokens.dart';

const _progressShare = 0.6;
const _buildSeconds = [4, 6, 5, 8, 7, 9, 6, 10];
const _queuedJobs = [2, 4, 3, 5, 6, 4];

final surfaceSection = CatalogSection('surface', 'Surface', [
  CatalogEntry(
    'SurfaceView',
    (context, _) => Examples([
      Example(
        'Settings',
        Stage(
          width: Widths.form,
          child: Padding(
            padding: const EdgeInsets.all(Space.md),
            child: _LiveSurface(
              Surface.fromJson({
                'v': 1,
                'title': 'Settings',
                'children': [
                  {
                    'type': 'section',
                    'title': 'Notes',
                    'action': {
                      'type': 'button',
                      'id': 'new-note',
                      'label': 'New',
                      'kind': 'quiet',
                      'icon': 'plus',
                    },
                    'children': [
                      {
                        'type': 'row',
                        'label': 'Sync',
                        'description': 'Keep notes the same on every device.',
                        'trailing': {
                          'type': 'toggle',
                          'id': 'sync',
                          'value': true,
                          'name': 'Sync',
                        },
                      },
                      {
                        'type': 'row',
                        'label': 'Theme',
                        'description': 'Light or dark for this page.',
                        'trailing': {
                          'type': 'choice',
                          'id': 'theme',
                          'value': 'light',
                          'style': 'segmented',
                          'options': [
                            {'value': 'light', 'label': 'Light'},
                            {'value': 'dark', 'label': 'Dark'},
                          ],
                        },
                      },
                      {
                        'type': 'row',
                        'label': 'Language',
                        'stacked': true,
                        'trailing': {
                          'type': 'choice',
                          'id': 'language',
                          'value': 'en',
                          'style': 'menu',
                          'options': [
                            {'value': 'en', 'label': 'English'},
                            {'value': 'de', 'label': 'German'},
                          ],
                        },
                      },
                      {
                        'type': 'field',
                        'id': 'display-name',
                        'value': 'Notes',
                        'placeholder': 'Display name',
                      },
                      {
                        'type': 'actions',
                        'children': [
                          {
                            'type': 'button',
                            'id': 'save-settings',
                            'label': 'Save changes',
                            'kind': 'primary',
                            'icon': 'check',
                            'value': 'save',
                          },
                          {
                            'type': 'button',
                            'id': 'reset-settings',
                            'label': 'Reset',
                            'kind': 'secondary',
                            'value': 'reset',
                          },
                        ],
                      },
                      {
                        'type': 'notice',
                        'tone': 'info',
                        'title': 'Tip',
                        'message': 'Changes sync when you are online.',
                      },
                    ],
                  },
                ],
              }),
            ),
          ),
        ),
      ),
      Example(
        'List with actions',
        Stage(
          width: Widths.form,
          child: Padding(
            padding: const EdgeInsets.all(Space.md),
            child: _LiveSurface(
              Surface.fromJson({
                'v': 1,
                'children': [
                  {
                    'type': 'list',
                    'items': [
                      {
                        'id': 'note-review',
                        'title': 'Weekly review',
                        'detail': 'Last edited today',
                        'meta': '2 pages',
                        'icon': 'page',
                        'status': {
                          'type': 'status',
                          'text': 'Ready',
                          'tone': 'good',
                        },
                        'actions': [
                          {
                            'type': 'button',
                            'id': 'open-review',
                            'label': 'Open',
                            'kind': 'quiet',
                            'value': 'open-review',
                          },
                        ],
                        'selected': true,
                        'tappable': true,
                      },
                      {
                        'id': 'note-shopping',
                        'title': 'Shopping list',
                        'detail': 'Shared with the team',
                        'meta': 'Updated yesterday',
                        'icon': 'listChecks',
                        'status': {
                          'type': 'status',
                          'text': 'Needs review',
                          'tone': 'warning',
                        },
                        'actions': [
                          {
                            'type': 'button',
                            'id': 'open-shopping',
                            'label': 'Open',
                            'kind': 'quiet',
                            'value': 'open-shopping',
                          },
                        ],
                        'tappable': true,
                      },
                    ],
                  },
                ],
              }),
            ),
          ),
        ),
      ),
      Example(
        'Empty',
        Stage(
          width: Widths.form,
          child: Padding(
            padding: const EdgeInsets.all(Space.md),
            child: _LiveSurface(
              Surface.fromJson({
                'v': 1,
                'children': [
                  {
                    'type': 'list',
                    'items': [],
                    'empty': {
                      'type': 'empty',
                      'title': 'No notes yet',
                      'message': 'Create a note to see it here.',
                      'icon': 'inbox',
                      'action': {
                        'type': 'button',
                        'id': 'new-note-empty',
                        'label': 'New note',
                        'kind': 'primary',
                        'value': 'new',
                      },
                    },
                  },
                ],
              }),
            ),
          ),
        ),
      ),
      Example(
        'Facts and progress',
        Stage(
          width: Widths.form,
          child: Padding(
            padding: const EdgeInsets.all(Space.md),
            child: _LiveSurface(
              Surface.fromJson({
                'v': 1,
                'children': [
                  {
                    'type': 'card',
                    'title': 'Workspace',
                    'detail': 'Facts about this note',
                    'children': [
                      {
                        'type': 'facts',
                        'items': [
                          {'label': 'Workspace', 'value': 'Notes'},
                          {
                            'label': 'Device',
                            'value': 'H4PD-R8TN-B7QK',
                            'copy': true,
                          },
                          {'label': 'Plan', 'value': 'Personal'},
                        ],
                      },
                    ],
                  },
                  {
                    'type': 'progress',
                    'value': _progressShare,
                    'label': 'Syncing 3 of 5 notes',
                  },
                ],
              }),
            ),
          ),
        ),
      ),
      Example(
        'Chart, table and checklist',
        Stage(
          width: Widths.form,
          child: Padding(
            padding: const EdgeInsets.all(Space.md),
            child: _LiveSurface(
              Surface.fromJson({
                'v': 1,
                'children': [
                  {
                    'type': 'section',
                    'title': 'Builds',
                    'children': [
                      {
                        'type': 'chart',
                        'values': _buildSeconds,
                        'label': 'Last 8 builds',
                        'value': '10 s',
                      },
                      {
                        'type': 'chart',
                        'values': _queuedJobs,
                        'label': 'Queue',
                        'value': '6 jobs',
                        'style': 'bars',
                      },
                    ],
                  },
                  {
                    'type': 'section',
                    'title': 'Runs',
                    'children': [
                      {
                        'type': 'table',
                        'columns': [
                          {'label': 'Run'},
                          {'label': 'Agent', 'align': 'end'},
                          {'label': 'Duration', 'align': 'end', 'mono': true},
                        ],
                        'rows': [
                          ['build-14', 'acme-01', '1m 12s'],
                          ['test-91', 'acme-02', '48s'],
                        ],
                      },
                      {
                        'type': 'checklist',
                        'items': [
                          {
                            'id': 'lint',
                            'label': 'Lint',
                            'detail': 'No warnings',
                            'checked': true,
                          },
                          {'id': 'docs', 'label': 'Update docs'},
                          {
                            'id': 'publish',
                            'label': 'Publish',
                            'detail': 'Waiting for approval',
                            'enabled': false,
                          },
                        ],
                      },
                    ],
                  },
                ],
              }),
            ),
          ),
        ),
      ),
      Example('Grid, narrow', _overview(Widths.dialog)),
      Example('Grid, wide', _overview(Sample.wideWindow)),
      Example(
        'Unknown part',
        Stage(
          width: Widths.form,
          child: Padding(
            padding: const EdgeInsets.all(Space.md),
            child: _LiveSurface(
              Surface.fromJson({
                'v': 1,
                'children': [
                  {
                    'type': 'section',
                    'title': 'Newer part',
                    'children': [
                      {
                        'type': 'hologram',
                        'fallback':
                            'This part needs a newer version of the app.',
                      },
                    ],
                  },
                ],
              }),
            ),
          ),
        ),
      ),
    ]),
    summary:
        'Draws a page from a plain JSON description with the kit\'s '
        'components and sends each action as a SurfaceIntent.',
  ),
]);

/// The same page in a narrow and in a wide place.
Widget _overview(double width) => Stage(
  width: width,
  child: Padding(
    padding: const EdgeInsets.all(Space.md),
    child: _LiveSurface(
      Surface.fromJson({
        'v': 1,
        'children': [
          {
            'type': 'grid',
            'children': [
              {
                'type': 'stat',
                'label': 'Passed',
                'value': '94 %',
                'detail': '45 of 48',
                'status': {'type': 'status', 'text': 'Good', 'tone': 'good'},
                'tone': 'moss',
              },
              {
                'type': 'stat',
                'label': 'Typical time',
                'value': '10 s',
                'tone': 'sky',
              },
              {
                'type': 'card',
                'title': 'Build time',
                'wide': true,
                'children': [
                  {
                    'type': 'chart',
                    'values': _buildSeconds,
                    'label': 'Last 8 builds',
                    'style': 'bars',
                  },
                ],
              },
            ],
          },
          {
            'type': 'split',
            'main': [
              {
                'type': 'list',
                'items': [
                  {
                    'id': 'build-14',
                    'title': 'Faster start',
                    'detail': 'main',
                    'icon': 'gitCommit',
                  },
                  {
                    'id': 'build-13',
                    'title': 'New icons',
                    'detail': 'main',
                    'icon': 'gitCommit',
                  },
                ],
              },
            ],
            'side': [
              {
                'type': 'tile',
                'id': 'machines',
                'title': 'Machines',
                'detail': '3 in use',
                'icon': 'server',
                'tone': 'lilac',
                'tappable': true,
              },
            ],
          },
        ],
      }),
    ),
  ),
);

class _LiveSurface extends StatefulWidget {
  const _LiveSurface(this.surface);

  final Surface surface;

  @override
  State<_LiveSurface> createState() => _LiveSurfaceState();
}

class _LiveSurfaceState extends State<_LiveSurface> {
  late Surface _surface = widget.surface;

  @override
  void didUpdateWidget(_LiveSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.surface, widget.surface)) {
      _surface = widget.surface;
    }
  }

  void _apply(SurfaceIntent intent) {
    final json = _surface.toJson();
    if (_setValue(json, intent)) {
      setState(() => _surface = Surface.fromJson(json));
    }
  }

  bool _setValue(Object? node, SurfaceIntent intent) {
    if (node is Map<String, Object?>) {
      if (node['id'] == intent.id) {
        final type = node['type'];
        if (type == 'toggle' && intent.value is bool) {
          node['value'] = intent.value;
          return true;
        }
        if (type == 'checklist' && intent.value is bool) {
          final items = node['items'];
          if (items is List) {
            for (final item in items) {
              if (item is Map<String, Object?> && item['id'] == intent.id) {
                item['checked'] = intent.value;
                return true;
              }
            }
          }
          return false;
        }
        if ((type == 'choice' || type == 'field') && intent.value != null) {
          node['value'] = intent.value;
          return true;
        }
      }
      for (final value in List<Object?>.of(node.values)) {
        if (_setValue(value, intent)) return true;
      }
    } else if (node is List) {
      for (final value in node) {
        if (_setValue(value, intent)) return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => Actions(
    actions: {
      SurfaceIntent: IntentAction<SurfaceIntent>(
        (intent, context) => _apply(intent),
      ),
    },
    child: SurfaceView(_surface),
  );
}
