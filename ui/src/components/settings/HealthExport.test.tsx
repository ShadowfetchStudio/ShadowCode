import { afterEach, beforeEach, expect, it, vi } from "vitest";
import {
  cleanup,
  fireEvent,
  render,
  screen,
  waitFor,
} from "@testing-library/react";
import { HealthTab } from "./AdvancedPanels";
import { api } from "../../api";
import { exportDiagnostics } from "../../lib/transport";

vi.mock("../../api", () => ({
  api: { doctor: vi.fn(), skillCheck: vi.fn() },
}));
vi.mock("../../lib/transport", () => ({
  isNative: vi.fn(() => true),
  exportDiagnostics: vi.fn(),
}));

const content = '{"schema":1,"checks":[{"id":"runtime","status":"pass"}]}\n';
const report = () => ({
  ok: true,
  version: "fixture",
  suggestions: [],
  checks: [
    {
      id: "runtime",
      ok: true,
      status: "pass" as const,
      label: "Native runtime",
    },
  ],
  diagnostic_export: {
    id: "a".repeat(32),
    filename: "shadowcode-diagnostics.json",
    content,
    mime: "application/json",
    captured_at: "2026-01-01T00:00:00Z",
    byte_length: content.length,
  },
});

beforeEach(() => {
  vi.mocked(api.doctor).mockResolvedValue(report());
  // The Health page also runs the skill checker (report only).
  vi.mocked(api.skillCheck).mockResolvedValue({
    ok: true,
    checked: 0,
    errors: 0,
    warnings: 0,
    infos: 0,
    findings: [],
    note: "",
  });
  vi.mocked(exportDiagnostics).mockResolvedValue("shadowcode-diagnostics.json");
});
afterEach(() => {
  cleanup();
  vi.clearAllMocks();
});

it("shows an exact preview before the only save action", async () => {
  render(<HealthTab health={null} />);
  await screen.findByText("Native runtime");
  const previewButton = screen.getByRole("button", {
    name: "Preview diagnostics export",
  });
  expect(
    previewButton.compareDocumentPosition(screen.getByText("Native runtime")) &
      Node.DOCUMENT_POSITION_FOLLOWING,
  ).not.toBe(0);
  expect(exportDiagnostics).not.toHaveBeenCalled();
  expect(
    screen.queryByRole("button", { name: "Save diagnostics…" }),
  ).toBeNull();
  fireEvent.click(
    screen.getByRole("button", { name: "Preview diagnostics export" }),
  );
  expect(screen.getByLabelText("Diagnostics export preview").textContent).toBe(
    content,
  );
  expect(exportDiagnostics).not.toHaveBeenCalled();
  fireEvent.click(screen.getByRole("button", { name: "Save diagnostics…" }));
  await waitFor(() =>
    expect(exportDiagnostics).toHaveBeenCalledWith("a".repeat(32), content),
  );
  expect(await screen.findByText("Diagnostics saved.")).toBeTruthy();
});

it("recounts older exports that describe only statuses", async () => {
  const result = report();
  const file = JSON.stringify({
    scope: "Completed local Doctor check statuses only.",
    checks: [],
    omitted_checks: 2,
    runs: [{ status: "complete" }],
    log: { lines: ["event", "timing"] },
  });
  result.diagnostic_export.content = file;
  result.diagnostic_export.byte_length = file.length;
  vi.mocked(api.doctor).mockResolvedValueOnce(result);
  render(<HealthTab health={null} />);
  fireEvent.click(
    await screen.findByRole("button", { name: "Preview diagnostics export" }),
  );
  expect(screen.getByText(/Recent runs \(1\) · Filtered app log lines \(2\)/)).toBeTruthy();
  expect(screen.getByLabelText("Diagnostics export preview").textContent).toBe(file);
  expect(exportDiagnostics).not.toHaveBeenCalled();
});

it.each([
  { remote: false, populated: false },
  { remote: false, populated: true },
  { remote: true, populated: false },
  { remote: true, populated: true },
])(
  "reviews the saved scope and bytes (remote $remote, populated $populated)",
  async ({ remote, populated }) => {
    const result = report();
    result.checks[0].id = "unreviewed";
    result.checks[0].label = "Another check";
    const runs = populated
      ? [
          {
            status: "completed",
            run: {
              provider: "llamacpp",
              model_id: "local:gguf:(hidden)",
              settings_hash: "abc123abc123",
              recorded_at: 123,
            },
          },
        ]
      : [];
    const lines = populated && !remote ? ["event", "timing"] : [];
    // The displayed Doctor result contains one more check than the file.
    const scope =
      "App version, runtime, OS, architecture and capture time. " +
      "Doctor checks (0 included, 1 omitted) · " +
      `Recent runs (${runs.length}) · Filtered app log lines (${lines.length}).` +
      (remote ? " Remote access omits the app log." : "");
    const file = {
      schema: 1,
      scope,
      omitted_checks: 1,
      checks: [],
      runs,
      log: { lines },
    };
    const text = JSON.stringify(file, null, 2) + "\n";
    result.diagnostic_export.content = text;
    result.diagnostic_export.byte_length = new TextEncoder().encode(text).length;
    vi.mocked(api.doctor).mockResolvedValueOnce(result);
    render(<HealthTab health={null} />);
    fireEvent.click(
      await screen.findByRole("button", { name: "Preview diagnostics export" }),
    );

    expect(screen.getByText(scope)).toBeTruthy();
    expect(screen.getByText(/Filters can miss private details/)).toBeTruthy();
    expect(screen.getByText(/GitHub issues are public/)).toBeTruthy();
    const preview = screen.getByLabelText("Diagnostics export preview");
    expect(preview.textContent).toBe(text);
    expect(preview.tabIndex).toBe(0);
    expect(exportDiagnostics).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole("button", { name: "Save diagnostics…" }));
    expect(await screen.findByText("Diagnostics saved.")).toBeTruthy();
    expect(exportDiagnostics).toHaveBeenCalledTimes(1);
    expect(exportDiagnostics).toHaveBeenCalledWith(
      result.diagnostic_export.id,
      text,
    );
  },
);

it("hides the old preview while a new Doctor result is pending", async () => {
  render(<HealthTab health={null} />);
  await screen.findByText("Native runtime");
  fireEvent.click(
    screen.getByRole("button", { name: "Preview diagnostics export" }),
  );
  vi.mocked(api.doctor).mockImplementationOnce(() => new Promise(() => {}));
  fireEvent.click(screen.getByRole("button", { name: "Run again" }));
  expect(
    screen.queryByRole("button", { name: "Save diagnostics…" }),
  ).toBeNull();
  expect(exportDiagnostics).not.toHaveBeenCalled();
});
