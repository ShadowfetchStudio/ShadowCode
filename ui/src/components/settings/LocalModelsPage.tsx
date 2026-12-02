import { useCallback, useEffect, useRef, useState } from "react";
import { Eye, MessageSquareText } from "lucide-react";
import {
  api,
  type DownloadModel,
  type GgufEntry,
  type LocalCatalog,
} from "../../api";
import { useModelDownloads } from "../../hooks/useModelDownloads";
import { pickLocalModel } from "../../lib/transport";
import { DownloadList } from "../ModelDownloads";

export function formatBytes(bytes: number | null | undefined): string {
  if (!bytes || bytes <= 0) return "0 B";
  const units = ["B", "KB", "MB", "GB", "TB"];
  let value = bytes;
  let unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return `${value >= 10 || unit === 0 ? Math.round(value) : value.toFixed(1)} ${units[unit]}`;
}

const FITS: Record<string, string> = {
  gpu: "fits in GPU memory",
  cpu: "runs on CPU memory (slower)",
  no: "does not fit in this computer's memory",
};

/** Settings › Local models: the managed llama.cpp runtime, this computer's
 * hardware, the models on the list, free models to download, GGUF files to
 * add, and weights found in the Ollama store. */
export function LocalModelsPage({
  onChanged,
  onDownloaded,
  onToast,
}: {
  onChanged: () => void;
  /** A download finished; the app selects it when nothing is selected. */
  onDownloaded?: (model: DownloadModel) => void;
  onToast: (text: string, kind: "ok" | "err" | "info") => void;
}) {
  const [catalog, setCatalog] = useState<LocalCatalog | null>(null);
  const [error, setError] = useState("");
  const [path, setPath] = useState("");
  const [pending, setPending] = useState("");
  const [canceling, setCanceling] = useState(false);
  const activeLoad = useRef<{
    ticket: number;
    cancelAttempted: boolean;
    cancellation?: Promise<void>;
  } | null>(null);
  const operation = useRef(0);
  const catalogRequest = useRef(0);
  useEffect(
    () => () => {
      operation.current++;
      catalogRequest.current++;
    },
    [],
  );

  const load = useCallback(async (owner?: number) => {
    const request = ++catalogRequest.current;
    setError("");
    try {
      const next = await api.localModels();
      if (
        request === catalogRequest.current &&
        (owner === undefined || owner === operation.current)
      )
        setCatalog(next);
    } catch (e) {
      if (
        request === catalogRequest.current &&
        (owner === undefined || owner === operation.current)
      )
        setError(String(e));
    }
  }, []);
  useEffect(() => {
    void load();
  }, [load]);
  const downloads = useModelDownloads({
    onError: (text) => onToast(text, "err"),
    onInstalled: (model) => {
      void load();
      if (onDownloaded) onDownloaded(model);
      else {
        onToast(
          `${model.name} is downloaded and ready in the model picker.`,
          "ok",
        );
        onChanged();
      }
    },
  });

  async function run(
    key: string,
    action: () => Promise<unknown>,
    done?: string,
  ) {
    const ticket = ++operation.current;
    const loading = key.startsWith("load:")
      ? {
          ticket,
          cancelAttempted: false,
          cancellation: undefined as Promise<void> | undefined,
        }
      : null;
    activeLoad.current = loading;
    setPending(key);
    try {
      const result = (await action()) as
        { local_engine?: LocalCatalog } | undefined;
      // Keep load ownership until cancellation is confirmed. A rejected
      // cancellation must let this operation reconcile its eventual result.
      await loading?.cancellation;
      if (ticket !== operation.current) return;
      if (result && typeof result === "object" && result.local_engine)
        setCatalog(result.local_engine);
      else await load(ticket);
      await loading?.cancellation;
      if (ticket !== operation.current) return;
      if (done && !loading?.cancelAttempted) onToast(done, "ok");
      onChanged();
    } catch (e) {
      await loading?.cancellation;
      if (ticket !== operation.current) return;
      onToast(String(e), "err");
      await load(ticket);
    } finally {
      await loading?.cancellation;
      if (ticket === operation.current) {
        setPending("");
        activeLoad.current = null;
      }
    }
  }

  async function cancelLoading() {
    const loading = activeLoad.current;
    if (!loading || loading.cancellation) return;
    let ticket = loading.ticket;
    let release!: () => void;
    loading.cancelAttempted = true;
    loading.cancellation = new Promise<void>((resolve) => {
      release = resolve;
    });
    setCanceling(true);
    let canceled = false;
    try {
      await api.unloadLocalModel();
      if (ticket !== operation.current) return;
      // Only a successful unload supersedes the load (and its catalog reads).
      ticket = ++operation.current;
      canceled = true;
      activeLoad.current = null;
      await load(ticket);
      if (ticket !== operation.current) return;
      onToast("Model loading canceled", "ok");
      onChanged();
    } catch (e) {
      if (ticket === operation.current) onToast(String(e), "err");
    } finally {
      if (ticket === operation.current) {
        setCanceling(false);
        if (canceled) setPending("");
      }
      loading.cancellation = undefined;
      release();
    }
  }

  async function choose(folder: boolean) {
    try {
      const picked = await pickLocalModel(folder);
      if (picked) setPath(picked);
    } catch (e) {
      onToast(String(e), "err");
    }
  }

  const hardware = catalog?.hardware;
  const runtime = catalog?.runtime;
  const loaded = catalog?.loaded;
  const models = catalog?.models || [];
  const contextSize = catalog?.context_size;
  const contextOptions = [0, 2048, 4096, 8192, 16384, 32768, 65536, 131072, 262144];
  if (contextSize !== undefined && !contextOptions.includes(contextSize)) {
    contextOptions.push(contextSize);
    contextOptions.sort((a, b) => a - b);
  }
  const ollama = catalog?.ollama_store;
  const hardwareLine = hardware
    ? [
        hardware.cpu_cores ? `${hardware.cpu_cores} CPU threads` : "",
        hardware.ram_bytes ? `${formatBytes(hardware.ram_bytes)} RAM` : "",
        hardware.gpu
          ? `${hardware.gpu}${hardware.vram_bytes ? ` (${formatBytes(hardware.vram_bytes)})` : ""}`
          : "",
      ]
        .filter(Boolean)
        .join(" · ")
    : "";
  return (
    <section className="settings-page">
      <h3>Local models</h3>
      <p className="hint">
        Models here run on this computer through ShadowCode's managed llama.cpp
        runtime, one at a time: free, private and without an account. Download
        one below or add a GGUF file you already have. Nothing downloads until
        you choose Download.
      </p>
      {error && (
        <p className="health-bad" role="alert">
          {error}
        </p>
      )}
      {!catalog && !error && <p role="status">Reading local models…</p>}
      {catalog && (
        <>
          <div className="kv local-runtime">
            {contextSize !== undefined && (
              <div>
                <label htmlFor="local-context-size">Maximum context</label>
                <select
                  id="local-context-size"
                  aria-describedby="local-context-hint"
                  value={contextSize}
                  disabled={Boolean(pending)}
                  onChange={(event) => {
                    const value = Number(event.target.value);
                    void run("context", async () => {
                      await api.saveConfig({ local_engine: { context_size: value } });
                    }, "Local context limit saved");
                  }}
                >
                  {contextOptions.map((size) => (
                    <option key={size} value={size}>
                      {size === 0 ? "Automatic" : `${size.toLocaleString()} tokens`}
                    </option>
                  ))}
                </select>
              </div>
            )}
            <div>
              <span>Runtime support</span>
              <code
                className={
                  runtime?.state === "ready" ? "health-ok" : "health-bad"
                }
              >
                {runtime?.state === "ready"
                  ? `Ready · ${runtime.backend === "vulkan" ? "Vulkan" : runtime.backend === "metal" ? "Metal" : runtime.backend === "cpu" ? "CPU" : runtime.backend || "unknown backend"}${runtime.version ? ` · ${runtime.version}` : ""}`
                  : runtime?.state === "setup_required"
                    ? "Setup required"
                    : "Unavailable"}
              </code>
            </div>
            {runtime?.detail && (
              <div>
                <span>Detail</span>
                <code>{runtime.detail}</code>
              </div>
            )}
            {hardwareLine && (
              <div>
                <span>Hardware</span>
                <code>{hardwareLine}</code>
              </div>
            )}
            {typeof hardware?.available_bytes === "number" && (
              <div>
                <span>Estimated memory headroom</span>
                <code>
                  {formatBytes(hardware.available_bytes)} · sampled when
                  refreshed, not an allocation guarantee
                </code>
              </div>
            )}
            {hardware?.devices && hardware.devices.length > 0 && (
              <div>
                <span>Devices</span>
                <code>{hardware.devices.join(" · ")}</code>
              </div>
            )}
            <div>
              <span>Loaded</span>
              <code>
                {loaded
                  ? `${loaded.name}${loaded.cpu_fallback ? " · CPU fallback" : loaded.backend ? ` · ${loaded.backend} requested` : ""}${loaded.context_tokens ? ` · ${loaded.context_tokens.toLocaleString()} tokens context` : ""}`
                  : "No model loaded"}
              </code>
            </div>
          </div>
          {contextSize !== undefined && (
            <p className="hint" id="local-context-hint">
              A smaller context uses less memory and fits less conversation history.
              The limit applies the next time a local model loads.
            </p>
          )}
          {loaded?.fallback_reason && (
            <p className="hint">Fallback reason: {loaded.fallback_reason}</p>
          )}
          {typeof loaded?.in_use === "number" && loaded.in_use > 0 && (
            <p className="hint">
              In use by {loaded.in_use} active request
              {loaded.in_use === 1 ? "" : "s"}. Stop the task before unloading.
            </p>
          )}
          {pending.startsWith("load:") && !canceling && (
            <div className="notice" role="status">
              <span>Loading model. You can cancel while it prepares.</span>
              <button
                type="button"
                className="ghost"
                onClick={() => void cancelLoading()}
              >
                Cancel loading
              </button>
            </div>
          )}
          {canceling && <p role="status">Canceling model load…</p>}
          {loaded && (
            <button
              type="button"
              className="ghost"
              disabled={Boolean(pending)}
              onClick={() =>
                void run(
                  "unload",
                  () => api.unloadLocalModel(),
                  "Model unloaded",
                )
              }
            >
              {pending === "unload" ? "Unloading…" : `Unload ${loaded.name}`}
            </button>
          )}
          <h4>Your models</h4>
          {models.length === 0 && (
            <p className="hint">
              No models yet. Download a free one below, or add a GGUF file you
              already have.
            </p>
          )}
          {models.map((model) => (
            <ModelRow
              key={model.id}
              model={model}
              loaded={loaded?.id === model.id}
              pending={pending}
              vram={hardware?.vram_bytes || null}
              ram={hardware?.ram_bytes || null}
              onLoad={() =>
                void run(
                  `load:${model.id}`,
                  () => api.loadLocalModel(model.id),
                  `${model.name} loaded`,
                )
              }
              onUnload={() =>
                void run(
                  "unload",
                  () => api.unloadLocalModel(),
                  "Model unloaded",
                )
              }
              onRemove={() => {
                const download = downloads.catalog?.models.find(
                  (d) => d.model_id === model.id,
                );
                if (model.source === "download" && download)
                  void downloads.remove(download.id).then((ok) => {
                    if (ok) onToast(`${model.name} deleted.`, "ok");
                    void load();
                    onChanged();
                  });
                else
                  void run(
                    `remove:${model.id}`,
                    () => api.removeLocalModel(model.path),
                    "Removed from the list. The model file was not deleted.",
                  );
              }}
            />
          ))}
          <h4>Download a free model</h4>
          <p className="hint">
            Chosen for coding with tools, with a permissive license.
            {downloads.catalog?.recommended
              ? " The recommendation fits this computer's memory and graphics card."
              : ""}
          </p>
          <DownloadList downloads={downloads} />
          <h4>Add a model</h4>
          <div className="field">
            <label htmlFor="local-gguf">GGUF file or folder</label>
            <input
              id="local-gguf"
              value={path}
              onChange={(e) => setPath(e.target.value)}
              placeholder="/path/to/model.gguf or a folder"
            />
          </div>
          <div className="chip-row">
            <button
              type="button"
              className="ghost"
              onClick={() => void choose(false)}
            >
              Choose file…
            </button>
            <button
              type="button"
              className="ghost"
              onClick={() => void choose(true)}
            >
              Choose folder…
            </button>
            <button
              type="button"
              className="primary"
              disabled={!path.trim() || Boolean(pending)}
              onClick={() =>
                void run(
                  "add",
                  () => api.addLocalModel(path.trim()),
                  "Added",
                ).then(() => setPath(""))
              }
            >
              {pending === "add" ? "Adding…" : "Add"}
            </button>
          </div>
          {ollama && (
            <>
              <h4>Found in Ollama</h4>
              {!ollama.available ? (
                <p className="hint">
                  No Ollama model store found
                  {ollama.path ? ` at ${ollama.path}` : ""}.
                </p>
              ) : ollama.models.length === 0 ? (
                <p className="hint">
                  The Ollama store at {ollama.path} has no models.
                </p>
              ) : (
                <>
                  <p className="hint">
                    Importing uses the existing files in {ollama.path}; nothing
                    is copied or changed there.
                  </p>
                  <ul className="ollama-list">
                    {ollama.models.map((m) => (
                      <li key={m.tag}>
                        <span>
                          <strong>{m.tag}</strong>{" "}
                          <span className="dim">
                            {formatBytes(m.bytes)}
                            {m.projector ? " · vision projector" : ""}
                          </span>
                          {!m.compatible && (
                            <span className="health-bad"> · {m.reason}</span>
                          )}
                        </span>
                        {m.already_added ? (
                          <span className="dim">Added</span>
                        ) : m.compatible ? (
                          <button
                            type="button"
                            className="mini"
                            disabled={Boolean(pending)}
                            onClick={() =>
                              void run(
                                `import:${m.tag}`,
                                () => api.importOllama(m.tag),
                                `${m.tag} imported`,
                              )
                            }
                          >
                            {pending === `import:${m.tag}`
                              ? "Importing…"
                              : "Import"}
                          </button>
                        ) : (
                          <span className="dim">Not supported</span>
                        )}
                      </li>
                    ))}
                  </ul>
                </>
              )}
            </>
          )}
        </>
      )}
    </section>
  );
}

function ModelRow({
  model,
  loaded,
  pending,
  vram,
  ram,
  onLoad,
  onUnload,
  onRemove,
}: {
  model: GgufEntry;
  loaded: boolean;
  pending: string;
  vram: number | null;
  ram: number | null;
  onLoad: () => void;
  onUnload: () => void;
  onRemove: () => void;
}) {
  const memory = model.memory;
  const loading = pending === `load:${model.id}`;
  const downloaded = model.source === "download";
  const [confirming, setConfirming] = useState(false);
  return (
    <article className="local-model" aria-label={model.name}>
      <header>
        <strong>{model.name}</strong>
        {model.vision && (
          <span className="cap-badge">
            <Eye size={11} aria-hidden="true" /> Vision
          </span>
        )}
        {model.tools && model.tools_basis === "template_hint" && (
          <span className="cap-badge" title={model.tools_reason}>
            Tool hint
          </span>
        )}
        {model.tools && model.tools_basis === "known_template_profile" && (
          <span className="cap-badge" title={model.tools_reason}>
            Tool template
          </span>
        )}
        {model.tools === false && (
          <span className="cap-badge" title={model.tools_reason}>
            <MessageSquareText size={11} aria-hidden="true" /> Chat only
          </span>
        )}
        {loaded && <span className="avail avail-ready">Loaded</span>}
      </header>
      <p className="hint path">{model.path}</p>
      <p>
        {model.compatible ? (
          <span className="health-ok">Compatible</span>
        ) : (
          <span className="health-bad">Not compatible</span>
        )}
        {model.reason ? ` · ${model.reason}` : ""}
        {model.architecture && !model.reason?.includes(model.architecture)
          ? ` · ${model.architecture}`
          : ""}
        {` · ${formatBytes(model.bytes)}`}
      </p>
      {memory && (
        <p className="hint">
          Needs about {formatBytes(memory.total_bytes)} (weights{" "}
          {formatBytes(memory.weights_bytes)}, context cache{" "}
          {formatBytes(memory.kv_cache_bytes)}
          {memory.projector_bytes
            ? `, vision projector ${formatBytes(memory.projector_bytes)}`
            : ""}
          ) at{" "}
          {(memory.context_tokens || model.context_tokens).toLocaleString()}{" "}
          tokens
          {" · "}
          {vram ? `GPU ${formatBytes(vram)}` : "no GPU memory reported"}
          {ram ? ` · RAM ${formatBytes(ram)}` : ""}
          {model.fits ? ` · ${FITS[model.fits] || model.fits}` : ""}
        </p>
      )}
      {model.last_error && <p className="health-bad">{model.last_error}</p>}
      <div className="row">
        {loaded ? (
          <button
            type="button"
            className="ghost"
            disabled={Boolean(pending)}
            onClick={onUnload}
          >
            Unload
          </button>
        ) : (
          <button
            type="button"
            className="ghost"
            disabled={
              Boolean(pending) || !model.compatible || model.fits === "no"
            }
            title={
              !model.compatible
                ? model.reason
                : model.fits === "no"
                  ? "Not enough memory on this computer"
                  : undefined
            }
            onClick={onLoad}
          >
            {loading ? "Loading…" : "Load"}
          </button>
        )}
        {downloaded && confirming ? (
          <>
            <span className="hint">
              Delete the downloaded file ({formatBytes(model.bytes)})?
            </span>
            <button
              type="button"
              className="ghost danger-text"
              disabled={Boolean(pending)}
              onClick={() => {
                setConfirming(false);
                onRemove();
              }}
            >
              Delete
            </button>
            <button
              type="button"
              className="ghost"
              onClick={() => setConfirming(false)}
            >
              Keep
            </button>
          </>
        ) : (
          <button
            type="button"
            className="ghost danger-text"
            disabled={Boolean(pending)}
            title={
              downloaded
                ? "Deletes the downloaded file"
                : "Removes the entry; the file stays on disk"
            }
            onClick={downloaded ? () => setConfirming(true) : onRemove}
          >
            {downloaded ? "Delete" : "Remove"}
          </button>
        )}
      </div>
    </article>
  );
}
