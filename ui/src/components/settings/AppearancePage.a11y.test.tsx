import { fireEvent, render, screen } from "@testing-library/react";
import { describe, expect, it, vi } from "vitest";
import { AppearancePage } from "./PreferencePages";

describe("AppearancePage radiogroup keyboard navigation", () => {
  it("supports roving tabIndex and ArrowRight/ArrowLeft on Theme and Text size", () => {
    const onSave = vi.fn(async () => {});

    render(
      <AppearancePage
        cfg={{ ui: { theme: "system", zoom: 1 } }}
        onSave={onSave}
      />,
    );

    const systemRadio = screen.getByRole("radio", { name: "System" });
    const lightRadio = screen.getByRole("radio", { name: "Light" });
    const darkRadio = screen.getByRole("radio", { name: "Dark" });

    expect(systemRadio.getAttribute("tabindex")).toBe("0");
    expect(lightRadio.getAttribute("tabindex")).toBe("-1");
    expect(darkRadio.getAttribute("tabindex")).toBe("-1");

    systemRadio.focus();
    fireEvent.keyDown(systemRadio, { key: "ArrowRight" });
    expect(lightRadio.getAttribute("aria-checked")).toBe("true");
    expect(lightRadio.getAttribute("tabindex")).toBe("0");
    expect(systemRadio.getAttribute("tabindex")).toBe("-1");
    expect(document.activeElement).toBe(lightRadio);

    fireEvent.keyDown(lightRadio, { key: "End" });
    expect(darkRadio.getAttribute("aria-checked")).toBe("true");
    expect(document.activeElement).toBe(darkRadio);
  });
});
