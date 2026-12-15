import { createContext, useContext } from 'solid-js';
import { ActionScope, rootScope, type ActionMap } from '../behavior/intents.ts';

/** The nearest scope of Actions. Provide a child scope below a component that answers intents. */
export const ActionsContext = createContext<ActionScope>(rootScope);

/** A scope below the one in context, with `actions`. Call it in a component body. */
export function createActionScope(actions: ActionMap): ActionScope {
  return useContext(ActionsContext).child(actions);
}

export function useScope(): ActionScope {
  return useContext(ActionsContext);
}
