/// Draws a page from a plain JSON description with the kit's components.
///
/// A description holds finished values: no expressions, conditions, bindings
/// or templates. The owner computes and sends a new description when
/// something changes. It says what is shown, never colours, sizes or
/// positions.
///
/// ```json
/// {
///   "v": 1,
///   "title": "Settings",
///   "children": [
///     {
///       "type": "section",
///       "title": "Sync",
///       "children": [
///         {
///           "type": "row",
///           "label": "Sync",
///           "description": "Keep notes the same on every device.",
///           "trailing": {
///             "type": "toggle",
///             "id": "sync",
///             "value": true,
///             "name": "Sync"
///           }
///         }
///       ]
///     }
///   ]
/// }
/// ```
///
/// Every action comes back as a [SurfaceIntent]. A wrong or unknown part
/// becomes an [UnknownNode] and draws a short muted line instead. Compose
/// existing kit components only: no new control, and tokens only.
library;

export 'surface/surface_model.dart';
export 'surface/surface_view.dart';
