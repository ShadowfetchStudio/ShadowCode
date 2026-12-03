import { createContext, useContext, useEffect, useState } from "react";
import { botsApi, type Bot, type BotExchangePage } from "../lib/bots";
import { Dialog } from "./Dialog";
import { MessageTime } from "./MessageTime";
import "./BotExchange.css";

export const BotExchangeContext = createContext<{
  peers: Bot[];
  open: (peerId: string) => void;
} | null>(null);

export function BotExchangeLink({ peerId }: { peerId: string }) {
  const context = useContext(BotExchangeContext);
  if (!context?.peers.some((bot) => bot.id === peerId)) return null;
  return (
    <button type="button" className="link" onClick={() => context.open(peerId)}>
      Open exchange
    </button>
  );
}

function History({ botId, peerId }: { botId: string; peerId: string }) {
  const [cursors, setCursors] = useState<number[]>([]);
  const [retry, setRetry] = useState(0);
  const [result, setResult] = useState<BotExchangePage | null>(null);
  const [error, setError] = useState("");
  const before = cursors.at(-1);
  useEffect(() => {
    let current = true;
    setResult(null);
    setError("");
    botsApi.exchange(botId, peerId, before).then(
      (page) => {
        if (current) setResult(page);
      },
      (reason) => {
        if (current) setError(String(reason));
      },
    );
    return () => {
      current = false;
    };
  }, [botId, peerId, before, retry]);
  if (error)
    return (
      <>
        <p role="alert">{error}</p>
        <button
          type="button"
          className="ghost"
          onClick={() => setRetry((n) => n + 1)}
        >
          Retry
        </button>
      </>
    );
  if (!result) return <p role="status">Loading messages…</p>;
  return (
    <>
      {result.messages.length ? (
        <ol className="bot-exchange-messages" aria-label="Exchanged messages">
          {result.messages.map((message) => (
            <li key={message.id}>
              <strong>{message.sender}</strong> <MessageTime ts={message.ts} />
              <div>{message.message}</div>
            </li>
          ))}
        </ol>
      ) : (
        <p>No messages exchanged yet.</p>
      )}
      <div className="row">
        {result.has_older && (
          <button
            type="button"
            className="ghost"
            onClick={() => setCursors([...cursors, result.messages[0].id])}
          >
            Older messages
          </button>
        )}
        {!!cursors.length && (
          <button
            type="button"
            className="ghost"
            onClick={() => setCursors(cursors.slice(0, -1))}
          >
            Newer messages
          </button>
        )}
        <button
          type="button"
          className="ghost"
          onClick={() => setRetry((n) => n + 1)}
        >
          Refresh
        </button>
      </div>
    </>
  );
}

export function BotExchangeDialog({
  bot,
  peers,
  initialPeer,
  onClose,
}: {
  bot: Bot;
  peers: Bot[];
  initialPeer: string;
  onClose: () => void;
}) {
  const [peer, setPeer] = useState(initialPeer);
  const other = peers.find((b) => b.id === peer);
  return (
    <Dialog label="Bot exchange" onClose={onClose} className="modal bot-dialog">
      <header>
        <h2>{bot.profile.name}’s exchange</h2>
        <button type="button" className="ghost" onClick={onClose}>
          Close
        </button>
      </header>
      <label>
        Other bot{" "}
        <select
          value={other?.id || ""}
          onChange={(e) => setPeer(e.target.value)}
        >
          {!other && <option value="">Choose a bot</option>}
          {peers.map((b) => (
            <option key={b.id} value={b.id}>
              {b.profile.name}
            </option>
          ))}
        </select>
      </label>
      {other && <History key={other.id} botId={bot.id} peerId={other.id} />}
    </Dialog>
  );
}
