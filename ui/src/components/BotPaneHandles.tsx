import { useEffect, useLayoutEffect, useState, type RefObject } from "react";
import { readStore, writeStore } from "../lib/storage";
import { ResizeDivider } from "./shell/PanelResizeHandle";

type Pane = "sidebar" | "details";
const minSidebar = 158;
const minDetails = 240;
const minChat = 380;
const bounded = (width: number, min: number, max: number) =>
  Math.min(max, Math.max(min, width));
const key = (pane: Pane) => "shadow:bots-width:" + pane;

function saved(pane: Pane) {
  const raw = readStore(key(pane));
  const width = Number(raw);
  return raw && Number.isFinite(width) && width > 0 ? width : null;
}

export function BotPaneHandles({
  workspace,
  detailsOpen,
}: {
  workspace: RefObject<HTMLElement | null>;
  detailsOpen: boolean;
}) {
  const [frame, setFrame] = useState(0);
  const [preference, setPreference] = useState(() => ({
    sidebar: saved("sidebar"),
    details: saved("details"),
  }));
  useEffect(() => {
    const element = workspace.current;
    if (!element) return;
    const measure = () => setFrame(element.clientWidth);
    const observer = new ResizeObserver(measure);
    observer.observe(element);
    measure();
    return () => observer.disconnect();
  }, [workspace]);

  const sidebarDefault = bounded(frame * 0.18, minSidebar, 245);
  const detailsDefault = bounded(frame * 0.25, minDetails, 360);
  // The opposite pane's effective width limits each divider. Keep the saved
  // preferences intact when a drawer temporarily narrows the workspace.
  const available = Math.max(minSidebar + minDetails, frame - minChat);
  const desiredDetails = bounded(
    preference.details ?? detailsDefault,
    minDetails,
    Math.min(480, available - minSidebar),
  );
  const sidebarMax = Math.min(
    360,
    available - (detailsOpen ? desiredDetails : 0),
  );
  const sidebar = bounded(
    preference.sidebar ?? sidebarDefault,
    minSidebar,
    sidebarMax,
  );
  const detailsMax = Math.min(480, available - sidebar);
  const details = bounded(desiredDetails, minDetails, detailsMax);

  useLayoutEffect(() => {
    const element = workspace.current;
    if (!element || frame <= 950) return;
    element.style.setProperty("--bot-sidebar-width", sidebar + "px");
    element.style.setProperty("--bot-details-width", details + "px");
    return () => {
      element.style.removeProperty("--bot-sidebar-width");
      element.style.removeProperty("--bot-details-width");
    };
  }, [workspace, frame, sidebar, details]);

  function save(pane: Pane, value: number | null) {
    setPreference((previous) => ({ ...previous, [pane]: value }));
    writeStore(key(pane), value === null ? null : String(value));
  }
  if (frame <= 950) return null;
  return (
    <>
      <ResizeDivider
        label="Resize sidebar"
        controls="bots-roster"
        className="bot-resizer sidebar-resizer"
        minimum={minSidebar}
        maximum={Math.round(sidebarMax)}
        width={Math.round(sidebar)}
        direction={1}
        change={(v) =>
          save("sidebar", Math.round(bounded(v, minSidebar, sidebarMax)))
        }
        reset={() => save("sidebar", null)}
      />
      {detailsOpen && (
        <ResizeDivider
          label="Resize details"
          controls="bot-details"
          className="bot-resizer details-resizer"
          minimum={minDetails}
          maximum={Math.round(detailsMax)}
          width={Math.round(details)}
          direction={-1}
          change={(v) =>
            save("details", Math.round(bounded(v, minDetails, detailsMax)))
          }
          reset={() => save("details", null)}
        />
      )}
    </>
  );
}
