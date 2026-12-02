import { useMemo, useRef, useState } from "react";
import { Search, X } from "lucide-react";
import type { Bot } from "../lib/bots";
import { BotAvatar } from "./BotProfileDialog";
import { Dialog } from "./Dialog";

const pageSize = 40;

export function BotFinder({
  bots,
  locked,
  onOpen,
  onClose,
}: {
  bots: Bot[];
  locked: boolean;
  onOpen: (bot: Bot) => void;
  onClose: () => void;
}) {
  const [query, setQuery] = useState("");
  const [limit, setLimit] = useState(pageSize);
  const list = useRef<HTMLUListElement>(null);
  const input = useRef<HTMLInputElement>(null);
  const matches = useMemo(() => {
    const words = query.toLocaleLowerCase().trim().split(/\s+/).filter(Boolean);
    return bots.filter(({ profile }) => {
      const label = [profile.name, profile.label, profile.section]
        .join(" ")
        .toLocaleLowerCase();
      return words.every((word) => label.includes(word));
    });
  }, [bots, query]);
  return (
    <Dialog
      label="Find a bot"
      onClose={onClose}
      className="modal bot-dialog bot-finder"
    >
      <header>
        <h2>Find a bot</h2>
        <button className="icon-btn" aria-label="Close" onClick={onClose}>
          <X size={17} />
        </button>
      </header>
      <div className="bot-search-field">
        <Search size={17} aria-hidden="true" />
        <input
          ref={input}
          type="search"
          autoFocus
          aria-label="Search bots"
          placeholder="Name, job title, or section"
          value={query}
          onChange={(e) => {
            setQuery(e.target.value);
            setLimit(pageSize);
          }}
          onKeyDown={(e) => {
            if (e.nativeEvent.isComposing || locked) return;
            if (e.key === "ArrowDown" && matches.length) {
              e.preventDefault();
              list.current?.querySelector("button")?.focus();
            } else if (e.key === "Enter" && matches.length === 1) {
              e.preventDefault();
              onOpen(matches[0]);
            }
          }}
        />
      </div>
      <p className="bot-search-count" role="status">
        {matches.length
          ? `${matches.length} ${matches.length === 1 ? "bot" : "bots"}`
          : "No matching bots"}
      </p>
      {matches.length > 0 && (
        <ul
          ref={list}
          className="bot-search-results"
          aria-label="Matching bots"
          onKeyDown={(e) => {
            if (e.key !== "ArrowDown" && e.key !== "ArrowUp") return;
            const buttons = Array.from(
              list.current?.querySelectorAll("button") || [],
            );
            const index = buttons.indexOf(e.target as HTMLButtonElement);
            if (index < 0) return;
            e.preventDefault();
            const next = index + (e.key === "ArrowDown" ? 1 : -1);
            if (next < 0) input.current?.focus();
            else buttons[next]?.focus();
          }}
        >
          {matches.slice(0, limit).map((bot) => (
            <li key={bot.id}>
              <button
                className="bot-result"
                disabled={locked}
                onClick={() => onOpen(bot)}
              >
                <BotAvatar profile={bot.profile} size={32} />
                <span className="bot-result-info">
                  <strong>{bot.profile.name}</strong>
                  {bot.profile.label && <small>{bot.profile.label}</small>}
                </span>
                {bot.profile.hidden && (
                  <small className="bot-result-hidden">Hidden</small>
                )}
              </button>
            </li>
          ))}
          {limit < matches.length && (
            <li>
              <button
                className="ghost"
                onClick={() => setLimit(limit + pageSize)}
              >
                Show more bots
              </button>
            </li>
          )}
        </ul>
      )}
    </Dialog>
  );
}
