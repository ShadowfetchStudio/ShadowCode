import { useEffect, useRef, useState } from "react";
import { X } from "lucide-react";
import { Dialog } from "./Dialog";
import { MessageTime } from "./MessageTime";
import {
  botRoomApi,
  roomRequestId,
  type RoomDraft,
  type RoomPage,
} from "../lib/botRoom";
import { readStore, writeStore } from "../lib/storage";
import type { Bot } from "../lib/bots";
import "./BotRoom.css";

function openDraft(key: string, activeId: string, bots: Bot[]): RoomDraft {
  const empty = {
    message: "",
    recipient_ids: bots.some((b) => b.id === activeId) ? [activeId] : [],
    request_id: "",
  };
  try {
    const stored = JSON.parse(readStore(key) || "null");
    if (
      typeof stored?.message !== "string" ||
      typeof stored.request_id !== "string" ||
      !Array.isArray(stored.recipient_ids)
    )
      return empty;
    const ids = Array.from(
      new Set<string>(
        stored.recipient_ids.filter((id: unknown) =>
          bots.some((b) => b.id === id),
        ),
      ),
    ).slice(0, 8);
    return {
      message: stored.message,
      recipient_ids: ids,
      request_id:
        ids.length === stored.recipient_ids.length ? stored.request_id : "",
    };
  } catch {
    return empty;
  }
}

export function BotRoom({
  workspace,
  bots,
  activeId,
  lastReply,
  onClose,
}: {
  workspace: string;
  bots: Bot[];
  activeId: string;
  lastReply?: string;
  onClose: () => void;
}) {
  const key = "shadow:bot-room-draft:" + workspace;
  const [draft, setDraft] = useState(() => openDraft(key, activeId, bots));
  const [filter, setFilter] = useState("");
  const [choiceLimit, setChoiceLimit] = useState(24);
  const [cursor, setCursor] = useState<number[]>([]);
  const [reload, setReload] = useState(0);
  const [page, setPage] = useState<RoomPage | null>(null);
  const [loadError, setLoadError] = useState("");
  const [postError, setPostError] = useState("");
  const [receipt, setReceipt] = useState("");
  const [busy, setBusy] = useState(false);
  const sending = useRef(false);
  const before = cursor.at(-1);
  useEffect(() => {
    let current = true;
    setPage(null);
    setLoadError("");
    botRoomApi.history(workspace, before).then(
      (value) => {
        if (current) setPage(value);
      },
      (reason) => {
        if (current) setLoadError(String(reason));
      },
    );
    return () => {
      current = false;
    };
  }, [before, reload, workspace]);
  const names = draft.recipient_ids
    .map((id) => bots.find((b) => b.id === id)?.profile.name)
    .filter(Boolean);
  const search = filter.trim().toLocaleLowerCase();
  const choices = bots.filter((b) =>
    (b.profile.name + " " + b.profile.label)
      .toLocaleLowerCase()
      .includes(search),
  );
  const text = draft.message.trim();
  const tooLong = new TextEncoder().encode(text).length > 2000;
  const canPost =
    names.length === draft.recipient_ids.length &&
    names.length >= 2 &&
    names.length <= 8 &&
    !!text &&
    !tooLong;
  function change(next: RoomDraft) {
    setPostError("");
    setReceipt("");
    const updated = { ...next, request_id: "" };
    setDraft(updated);
    writeStore(key, JSON.stringify(updated));
  }
  async function post() {
    if (!canPost || sending.current) return;
    sending.current = true;
    setBusy(true);
    setPostError("");
    setReceipt("");
    try {
      const pending = {
        ...draft,
        request_id: draft.request_id || roomRequestId(),
      };
      setDraft(pending);
      writeStore(key, JSON.stringify(pending));
      const result = await botRoomApi.post(workspace, {
        ...pending,
        message: text,
      });
      const cleared = {
        message: "",
        recipient_ids: pending.recipient_ids,
        request_id: "",
      };
      setDraft(cleared);
      writeStore(key, JSON.stringify(cleared));
      setReceipt(`Posted for ${result.message.recipients.length} bots.`);
      setCursor([]);
      setReload((n) => n + 1);
    } catch (reason) {
      setPostError(String(reason));
    } finally {
      sending.current = false;
      setBusy(false);
    }
  }
  return (
    <Dialog
      label="Project room"
      onClose={() => {
        if (!sending.current) onClose();
      }}
      className="modal bot-dialog bot-room"
    >
      <header>
        <h2>Project room</h2>
        <button
          className="icon-btn"
          type="button"
          aria-label="Close project room"
          disabled={busy}
          onClick={onClose}
        >
          <X size={18} />
        </button>
      </header>
      <p className="hint">
        Each selected bot’s model receives its two latest notes on its next
        task. Anyone with access to this project room can read its history.
      </p>
      <div className="bot-room-layout">
        <section aria-label="Room history" className="bot-room-history">
          <header>
            <h3>History</h3>
            <button
              className="ghost"
              type="button"
              onClick={() => setReload((n) => n + 1)}
            >
              Refresh
            </button>
          </header>
          {loadError ? (
            <p role="alert" className="error">
              {loadError}
            </p>
          ) : !page ? (
            <p role="status">Loading notes…</p>
          ) : page.messages.length ? (
            <ol>
              {page.messages.map((m) => (
                <li key={m.id}>
                  <strong>You</strong> <MessageTime ts={m.ts} />
                  <small>To {m.recipients.map((r) => r.name).join(", ")}</small>
                  <p>{m.message}</p>
                </li>
              ))}
            </ol>
          ) : (
            <p className="hint">No notes in this room yet.</p>
          )}
          <nav aria-label="History pages">
            {page?.has_older && !!page.messages.length && (
              <button
                type="button"
                className="ghost"
                onClick={() => setCursor([...cursor, page.messages[0].id])}
              >
                Older notes
              </button>
            )}
            {!!cursor.length && (
              <button
                type="button"
                className="ghost"
                onClick={() => setCursor(cursor.slice(0, -1))}
              >
                Newer notes
              </button>
            )}
          </nav>
        </section>
        <form
          onSubmit={(e) => {
            e.preventDefault();
            void post();
          }}
        >
          <fieldset disabled={busy}>
            <legend>Recipients</legend>
            {bots.length < 2 ? (
              <p className="hint">
                Create a second project bot to share a note.
              </p>
            ) : (
              <>
                <input
                  type="search"
                  aria-label="Filter recipients"
                  placeholder="Find a recipient"
                  value={filter}
                  onChange={(e) => {
                    setFilter(e.target.value);
                    setChoiceLimit(24);
                  }}
                />
                <div className="bot-room-choices">
                  {choices.slice(0, choiceLimit).map((b) => {
                    const checked = draft.recipient_ids.includes(b.id);
                    return (
                      <label className="check" key={b.id}>
                        <input
                          type="checkbox"
                          checked={checked}
                          disabled={!checked && names.length >= 8}
                          onChange={() =>
                            change({
                              ...draft,
                              recipient_ids: checked
                                ? draft.recipient_ids.filter(
                                    (id) => id !== b.id,
                                  )
                                : [...draft.recipient_ids, b.id],
                            })
                          }
                        />
                        <span>
                          {b.profile.name}
                          {b.profile.label && <small>{b.profile.label}</small>}
                        </span>
                      </label>
                    );
                  })}
                  {!choices.length && (
                    <span className="hint">No matching bots.</span>
                  )}
                  {choices.length > choiceLimit && (
                    <button
                      type="button"
                      className="ghost"
                      onClick={() => setChoiceLimit((n) => n + 24)}
                    >
                      More recipients
                    </button>
                  )}
                </div>
                <p className="hint">
                  {names.length
                    ? `Selected: ${names.join(", ")}`
                    : "Select 2 to 8 bots."}
                </p>
              </>
            )}
          </fieldset>
          <label>
            Note
            <textarea
              rows={4}
              value={draft.message}
              disabled={busy}
              aria-invalid={tooLong || undefined}
              onChange={(e) => change({ ...draft, message: e.target.value })}
            />
          </label>
          {tooLong && (
            <p role="alert" className="error">
              Shorten the note to 2,000 UTF-8 bytes.
            </p>
          )}
          {lastReply && !draft.message && (
            <button
              type="button"
              className="ghost"
              disabled={busy}
              onClick={() => change({ ...draft, message: lastReply })}
            >
              Copy last reply into note
            </button>
          )}
          <footer>
            <button
              className="primary"
              type="submit"
              disabled={!canPost || busy}
            >
              {busy ? "Posting…" : "Post note"}
            </button>
          </footer>
          {postError && (
            <p role="alert" className="error">
              {postError}
            </p>
          )}
          {receipt && <p role="status">{receipt}</p>}
        </form>
      </div>
    </Dialog>
  );
}
