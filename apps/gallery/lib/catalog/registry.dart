import 'catalog_model.dart';
import 'sections/buttons_section.dart';
import 'sections/canvas_section.dart';
import 'sections/choices_section.dart';
import 'sections/code_section.dart';
import 'sections/devices_section.dart';
import 'sections/dialogs_section.dart';
import 'sections/editor_section.dart';
import 'sections/fields_section.dart';
import 'sections/graph_section.dart';
import 'sections/icons_section.dart';
import 'sections/layout_section.dart';
import 'sections/lists_section.dart';
import 'sections/mascots_section.dart';
import 'sections/menus_section.dart';
import 'sections/navigation_section.dart';
import 'sections/pages_section.dart';
import 'sections/panels_section.dart';
import 'sections/search_section.dart';
import 'sections/status_section.dart';
import 'sections/surface_section.dart';
import 'sections/tokens_section.dart';

/// Every section of the catalog, in page order.
final List<CatalogSection> sections = [
  buttonsSection,
  fieldsSection,
  choicesSection,
  menusSection,
  dialogsSection,
  listsSection,
  pagesSection,
  panelsSection,
  surfaceSection,
  statusSection,
  searchSection,
  devicesSection,
  editorSection,
  codeSection,
  canvasSection,
  graphSection,
  navigationSection,
  layoutSection,
  iconsSection,
  mascotsSection,
  tokensSection,
  typeSection,
];
