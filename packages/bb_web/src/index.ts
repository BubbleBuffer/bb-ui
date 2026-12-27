// bb-web: the web twin of bb_ui. Import the styles once, set `data-theme` on
// an ancestor (`light`, `dark`, `touch`, `pawth`, `pawth-dark`), and use the components.
import './generated/tokens.css';
import './styles/components.css';

export { IconBtn, PrimaryButton, SecondaryButton, TextBtn } from './components/buttons.tsx';
export type { IconBtnProps, PrimaryButtonProps, SecondaryButtonProps, TextBtnProps } from './components/buttons.tsx';
export { AppTooltip } from './components/tooltip.tsx';
export type { AppTooltipProps } from './components/tooltip.tsx';
export { SystemInsets } from './components/system-insets.tsx';
export type { SystemInsetsProps } from './components/system-insets.tsx';
export { PlainField, FieldFrame, SearchField, ObscuredField } from './components/fields.tsx';
export type { PlainFieldProps, FieldFrameProps, SearchFieldProps, ObscuredFieldProps, TextInputAction, TextCapitalization } from './components/fields.tsx';
export { MenuSurface, MenuHeader, MenuItem, MenuSeparator, MenuList } from './components/menu.tsx';
export type { MenuSurfaceProps, MenuHeaderProps, MenuItemProps, MenuSeparatorProps, MenuListProps } from './components/menu.tsx';
export { TabStrip } from './components/tab-strip.tsx';
export type { TabOption, TabStripProps } from './components/tab-strip.tsx';
export { ResizeHandle } from './components/resize-handle.tsx';
export type { ResizeHandleProps } from './components/resize-handle.tsx';
export { showPopover, showModalPanel, showConfirm, ConfirmBox, DialogButton, InputBox } from './components/routes.tsx';
export type {
  ShowPopoverProps, ShowModalPanelProps, ShowConfirmProps, ConfirmBoxProps, DialogButtonProps, InputBoxProps, RouteHandle,
} from './components/routes.tsx';

export * from './behavior/intents.ts';
export * from './behavior/placement.ts';
export * from './behavior/shortcuts.ts';
export { ActionsContext, createActionScope } from './internal/scope.ts';
export type { ControlSizeName, IconSizeName, TypeRole } from './internal/names.ts';
export { createMotion, createMotionArt } from './motion/motion-art.ts';
export type {
  ArtAction, ArtBend, ArtChain, ArtColor, ArtEdge, ArtEasing, ArtKey, ArtLoop, ArtMap, ArtOutline, ArtPaint, ArtPainted, ArtPart, ArtPose, ArtSpring, ArtState,
  ArtStop, ArtTransition, ArtValues, Motion, MotionArt, MotionArtHandle, MotionArtOptions, MotionArtTouch, MotionFrame,
} from './motion/motion-art.ts';
export type { Ico } from './generated/icons.ts';
export { themeNames } from './generated/tokens.ts';
export type { ThemeName } from './internal/names.ts';
