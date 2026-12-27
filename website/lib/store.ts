import { useSyncExternalStore } from 'react';

/** State that lives outside of React. Components read parts of it with `useStore`. */
export class Store<State extends object> {
  private readonly listeners = new Set<() => void>();
  private readonly initial: State;

  constructor(private state: State) {
    this.initial = state;
  }

  get = () => this.state;
  getInitial = () => this.initial;

  set(change: Partial<State>) {
    const isNew = (Object.keys(change) as (keyof State)[]).some(key => !Object.is(this.state[key], change[key]));
    if (!isNew) return;
    this.state = { ...this.state, ...change };
    this.listeners.forEach(listener => listener());
  }

  subscribe = (listener: () => void) => {
    this.listeners.add(listener);
    return () => void this.listeners.delete(listener);
  };
}

/** Renders again only when the selected part changes. */
export function useStore<State extends object, Part>(store: Store<State>, select: (state: State) => Part) {
  return useSyncExternalStore(store.subscribe, () => select(store.get()), () => select(store.getInitial()));
}
