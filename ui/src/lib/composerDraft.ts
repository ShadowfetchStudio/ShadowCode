/** One synchronous draft per application window. Commands and navigation can
 * read the latest keystroke before any other part of the shell renders. */
export function createComposerDraft() {
  let text = "";
  const listeners = new Set<() => void>();
  return {
    get current() {
      return text;
    },
    getText: () => text,
    // Menus and Send readiness only depend on these distinctions.
    getKind: () => {
      if (!text) return "empty";
      const trimmed = text.trimStart();
      if (!trimmed) return "whitespace";
      return trimmed.startsWith("/") ? "command" : "message";
    },
    set(value: string | ((previous: string) => string)) {
      const next = typeof value === "function" ? value(text) : value;
      if (next === text) return;
      text = next;
      for (const listener of listeners) listener();
    },
    subscribe(listener: () => void) {
      listeners.add(listener);
      return () => {
        listeners.delete(listener);
      };
    },
  };
}

export type ComposerDraft = ReturnType<typeof createComposerDraft>;
