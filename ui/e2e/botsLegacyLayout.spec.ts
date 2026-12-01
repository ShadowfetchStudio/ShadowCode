import { readFileSync } from "node:fs";
import { expect, test } from "@playwright/test";

const stylesheet = readFileSync(
  new URL("../src/components/BotsWorkspace.css", import.meta.url),
  "utf8",
);

// Exercise the actual fallback stylesheet in a layout engine by selecting
// the same rule branches as WebKit without container queries.
const legacy = stylesheet
  .replaceAll("@container (", "@media print and (")
  .replace("@supports not (container-type: inline-size)", "@media all");

test("older webviews keep the bot chat usable with details open", async ({
  page,
}) => {
  for (const [viewport, frame, roster] of [
    [390, 390, 72], // remote phone
    [520, 520, 72], // minimum native window
    [1280, 500, 90], // a wide window with a narrow stage
    [1440, 1100, 198],
  ]) {
    await page.setViewportSize({ width: viewport, height: 800 });
    await page.setContent(`
      <style>* {box-sizing:border-box} body {margin:0}
        .bots-frame {width:${frame}px;height:600px}
        ${legacy}
      </style>
      <main class="bots-frame"><section class="bots-workspace details-open">
        <aside class="bots-roster"><button>New bot</button></aside>
        <section class="bot-chat"><button>Bot details</button></section>
        <aside class="bot-details"><button>Close details</button></aside>
      </section></main>`);
    const bounds = async (selector: string) => {
      const box = await page.locator(selector).boundingBox();
      expect(box).not.toBeNull();
      return box!;
    };
    const chat = await bounds(".bot-chat");
    const details = await bounds(".bot-details");
    expect((await bounds(".bots-roster")).width).toBeCloseTo(roster, 0);
    expect(chat.x).toBeCloseTo(roster, 0);
    expect(chat.width).toBeCloseTo(frame - roster, 0);
    expect(details.x + details.width).toBeCloseTo(frame, 0);
    expect(details.width).toBeCloseTo(Math.min(340, frame * 0.85), 0);
    await page.getByRole("button", { name: "Bot details" }).focus();
    await page.keyboard.press("Tab");
    await expect(
      page.getByRole("button", { name: "Close details" }),
    ).toBeFocused();
  }
});
