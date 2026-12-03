import { useEffect, useId, useRef, useState } from "react";
import { FileText, Plus } from "lucide-react";
import { botsApi } from "../lib/bots";

type Matches = {
  query: string;
  paths: string[];
  partial?: boolean;
  error?: string;
};

export function BotKnowledgeFields({
  files,
  onChange,
}: {
  files: string[];
  onChange: (files: string[]) => void;
}) {
  const description = useId();
  const textarea = useRef<HTMLTextAreaElement>(null);
  const search = useRef<HTMLInputElement>(null);
  const [draft, setDraft] = useState(() => files.join("\n"));
  const [error, setError] = useState("");
  const [term, setTerm] = useState("");
  const [matches, setMatches] = useState<Matches>();
  const [retry, setRetry] = useState(0);
  const query = term.trim();
  useEffect(() => {
    if (!query) return;
    let current = true;
    const timer = setTimeout(async () => {
      try {
        const result = await botsApi.knowledgeMatches(query);
        if (current)
          setMatches({
            query,
            paths: result.items.map((item) => item.path),
            partial: result.truncated,
          });
      } catch (reason) {
        if (current)
          setMatches({
            query,
            paths: [],
            error: String(reason) || "File search failed.",
          });
      }
    }, 120);
    return () => {
      current = false;
      clearTimeout(timer);
    };
  }, [query, retry]);
  const result = matches?.query === query ? matches : undefined;

  function update(value: string) {
    const paths = value
      .split("\n")
      .map((path) => path.trim())
      .filter(Boolean);
    const bytes = new TextEncoder().encode(paths.join("")).length;
    const problem =
      paths.length > 16
        ? "Choose up to 16 files."
        : bytes > 2048
          ? "The file paths exceed 2,048 bytes in total."
          : new Set(paths).size !== paths.length
            ? "List each path once."
            : "";
    textarea.current?.setCustomValidity(problem);
    setError(problem);
    setDraft(value);
    onChange(paths);
  }

  return (
    <div>
      <label>
        Find project files
        <input
          ref={search}
          type="search"
          maxLength={128}
          value={term}
          placeholder="Search by file name"
          onChange={(event) => setTerm(event.currentTarget.value)}
          onKeyDown={(event) => {
            if (event.key === "Enter" && !event.nativeEvent.isComposing)
              event.preventDefault();
          }}
        />
      </label>
      {query && (
        <div>
          {!result && (
            <p className="hint" role="status">
              Searching project files…
            </p>
          )}
          {result?.error && (
            <>
              <p className="error" role="alert">
                {result.error}
              </p>
              <button
                type="button"
                className="ghost"
                onClick={() => {
                  setMatches(undefined);
                  setRetry((n) => n + 1);
                }}
              >
                Retry search
              </button>
            </>
          )}
          {result && !result.error && result.paths.length === 0 && (
            <p className="hint" role="status">
              No matching project files.
            </p>
          )}
          {!!result?.paths.length && (
            <ul
              className="bot-search-results"
              aria-label="Matching project files"
            >
              {result.paths.map((path) => (
                <li key={path}>
                  <button
                    type="button"
                    disabled={files.includes(path) || files.length >= 16}
                    aria-label={
                      files.includes(path)
                        ? path + " already selected"
                        : "Add " + path
                    }
                    onClick={() => {
                      update([...files, path].join("\n"));
                      setTerm("");
                      search.current?.focus();
                    }}
                  >
                    <FileText size={14} aria-hidden="true" />
                    <span>{path}</span>
                    <Plus size={14} aria-hidden="true" />
                  </button>
                </li>
              ))}
            </ul>
          )}
          {result?.partial && (
            <p className="hint">
              Search covered part of this project. You can enter a path below.
            </p>
          )}
        </div>
      )}
      <label>
        Knowledge files
        <textarea
          ref={textarea}
          rows={3}
          placeholder="docs/style-guide.md"
          spellCheck={false}
          value={draft}
          aria-describedby={description}
          aria-invalid={!!error}
          onChange={(event) => update(event.currentTarget.value)}
        />
      </label>
      <p className="hint" id={description}>
        Select or enter up to 16 project-relative paths, one per line. The
        selected model receives the names and can read relevant files using its
        project tools.
      </p>
      {error && (
        <p className="error" role="alert">
          {error}
        </p>
      )}
    </div>
  );
}
