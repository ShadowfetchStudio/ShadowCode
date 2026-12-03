import { createContext, useContext, useRef, useState } from "react";
import { BookOpen } from "lucide-react";
import type { BotProcedure, BotProfile } from "../lib/bots";
import { Dialog } from "./Dialog";
import "./BotProcedures.css";

export const TeachTaskContext = createContext<(() => void) | null>(null);

export function TeachTaskAction({ disabled }: { disabled: boolean }) {
  const open = useContext(TeachTaskContext);
  return open ? (
    <button type="button" className="ghost" disabled={disabled} onClick={open}>
      <BookOpen size={15} aria-hidden="true" /> Teach a task
    </button>
  ) : null;
}

const bytes = (text: string) => new TextEncoder().encode(text).length;

function procedureError(procedures: BotProcedure[]) {
  if (procedures.length > 12) return "A bot can save up to 12 procedures.";
  const names = new Set<string>();
  let total = 0;
  for (const { name, steps } of procedures) {
    if (!name || !steps) return "Enter a task name and steps.";
    if ([...name].length > 80)
      return "Use up to 80 characters for the task name.";
    if (names.has(name.toLowerCase()))
      return "This bot already has a procedure with that name.";
    names.add(name.toLowerCase());
    const length = bytes(steps);
    if (length > 2000) return "Steps can use up to 2,000 bytes per procedure.";
    total += length;
  }
  return total > 8000
    ? "All saved steps together can use up to 8,000 bytes."
    : "";
}

export function BotProcedureEditor({
  profile,
  originalName,
  lastPlan,
  onSave,
  onClose,
}: {
  profile: BotProfile;
  originalName?: string;
  lastPlan?: string[];
  onSave: (profile: BotProfile) => Promise<void>;
  onClose: () => void;
}) {
  const existing = profile.procedures ?? [];
  const original = existing.find((p) => p.name === originalName);
  const [name, setName] = useState(original?.name ?? "");
  const [steps, setSteps] = useState(original?.steps ?? "");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const saving = useRef(false);
  const [removing, setRemoving] = useState(false);
  const next = { name: name.trim(), steps: steps.trim() };
  const procedures = original
    ? existing.map((p) => (p === original ? next : p))
    : [...existing, next];
  const invalid = procedureError(procedures);
  async function save(list: BotProcedure[]) {
    if (saving.current) return;
    saving.current = true;
    setBusy(true);
    setError("");
    try {
      await onSave({ ...profile, procedures: list });
      onClose();
    } catch (reason) {
      setError(String(reason));
    } finally {
      saving.current = false;
      setBusy(false);
    }
  }
  const title = removing
    ? "Remove procedure?"
    : original
      ? "Edit procedure"
      : "Teach a task";
  return (
    <Dialog
      label={title}
      onClose={() => {
        if (!saving.current) onClose();
      }}
      className="modal bot-dialog"
    >
      <h2>{title}</h2>
      {removing ? (
        <>
          <p>
            Remove “{original?.name}” from {profile.name}’s saved procedures?
          </p>
          <footer>
            <button
              type="button"
              className="ghost"
              disabled={busy}
              onClick={() => setRemoving(false)}
            >
              Keep procedure
            </button>
            <button
              type="button"
              className="ghost danger"
              disabled={busy}
              onClick={() => void save(existing.filter((p) => p !== original))}
            >
              Remove procedure
            </button>
          </footer>
        </>
      ) : (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            if (!invalid) void save(procedures);
          }}
        >
          <p className="hint">
            Save steps for {profile.name} to consult during its tasks. You can
            also add them to a draft in Activity.
          </p>
          <label>
            Task name
            <input
              required
              autoFocus
              value={name}
              disabled={busy}
              onChange={(e) => setName(e.target.value)}
            />
          </label>
          {!original && !steps && !!lastPlan?.length && (
            <button
              type="button"
              className="ghost"
              disabled={busy}
              onClick={() =>
                setSteps(
                  lastPlan
                    .map((title, index) => `${index + 1}. ${title}`)
                    .join("\n"),
                )
              }
            >
              Use steps from last completed task
            </button>
          )}
          <label>
            Steps to remember
            <textarea
              rows={6}
              required
              value={steps}
              disabled={busy}
              onChange={(e) => setSteps(e.target.value)}
            />
          </label>
          {invalid && name.trim() && steps.trim() && (
            <p role="alert" className="error">
              {invalid}
            </p>
          )}
          <footer>
            {original && (
              <button
                type="button"
                className="ghost danger"
                disabled={busy}
                onClick={() => setRemoving(true)}
              >
                Remove…
              </button>
            )}
            <span className="grow" />
            <button
              type="button"
              className="ghost"
              disabled={busy}
              onClick={onClose}
            >
              Cancel
            </button>
            <button
              type="submit"
              className="primary"
              disabled={busy || !!invalid}
            >
              {busy ? "Saving…" : "Save procedure"}
            </button>
          </footer>
        </form>
      )}
      {error && (
        <p role="alert" className="error">
          {error}
        </p>
      )}
    </Dialog>
  );
}
