import { cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, expect, it, vi } from "vitest";
import { newProfile } from "../lib/bots";
import { BotTemplate } from "./BotExtras";

afterEach(cleanup);

// A 160-pixel square JPEG thumbnail.
const photo =
  "data:image/jpeg;base64,/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAA0JCgsKCA0LCgsODg0PEyAVExISEyccHhcgLikxMC4pLSwzOko+MzZGNywtQFdBRkxOUlNSMj5aYVpQYEpRUk//2wBDAQ4ODhMREyYVFSZPNS01T09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT0//wAARCACgAKADASIAAhEBAxEB/8QAFQABAQAAAAAAAAAAAAAAAAAAAAH/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/8QAFgEBAQEAAAAAAAAAAAAAAAAAAAMF/8QAFBEBAAAAAAAAAAAAAAAAAAAAAP/aAAwDAQACEQMRAD8AgDSWAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAf/2Q==";
const fields = {
  format: "shadowcode-bot/1",
  name: "Jenna",
  label: "Editor",
  instructions: "Review drafts",
  shape: "hex" as const,
  color: "Blue" as const,
};

function review(text: string) {
  fireEvent.change(screen.getByRole("textbox", { name: "Bot template" }), {
    target: { value: text },
  });
  fireEvent.click(screen.getByRole("button", { name: "Review bot" }));
}

it("round-trips a bot photo while keeping app connections and roster settings local", () => {
  const profile = {
    ...newProfile(),
    ...fields,
    avatar_image: photo,
    apps: ["com.apple.finder"],
    knowledge_files: ["docs/private.md"],
    procedures: [{ name: "Internal review", steps: "Read local notes" }],
    primary: true,
  };
  const onImport = vi.fn();
  const shared = render(
    <BotTemplate profile={profile} onImport={onImport} onClose={vi.fn()} />,
  );
  const text = screen.getByRole<HTMLTextAreaElement>("textbox", {
    name: "Bot template",
  }).value;
  expect(JSON.parse(text)).toEqual({ ...fields, avatar_image: photo });
  shared.unmount();
  render(<BotTemplate onImport={onImport} onClose={vi.fn()} />);
  review(
    JSON.stringify({
      ...JSON.parse(text),
      apps: profile.apps,
      knowledge_files: profile.knowledge_files,
      procedures: profile.procedures,
      primary: true,
    }),
  );
  expect(onImport.mock.calls[0][0]).toEqual({
    ...newProfile(),
    name: fields.name,
    label: fields.label,
    instructions: fields.instructions,
    shape: fields.shape,
    color: fields.color,
    avatar_image: photo,
  });
});

it("opens a legacy template and enforces the original limit on non-image text", () => {
  const onImport = vi.fn();
  render(<BotTemplate onImport={onImport} onClose={vi.fn()} />);
  review(JSON.stringify(fields));
  expect(onImport).toHaveBeenCalledOnce();
  expect(onImport.mock.calls[0][0]).not.toHaveProperty("avatar_image");
  review(JSON.stringify({ ...fields, extra: "x".repeat(16_000) }));
  expect(onImport).toHaveBeenCalledOnce();
  expect(screen.getByRole("status").textContent).toMatch(/too large/);
});

it.each([
  { avatar_image: "https://example.com/avatar.jpg" },
  { avatar_image: "data:image/jpeg;base64,dGV4dA==" },
  { avatar_image: "data:image/jpeg;base64," + "A".repeat(65_536) },
  { instructions: "🌻".repeat(2001) },
  { name: "A".repeat(81) },
  { label: "L".repeat(121) },
])("rejects invalid profile data before review", (invalid) => {
  const onImport = vi.fn();
  render(<BotTemplate onImport={onImport} onClose={vi.fn()} />);
  review(JSON.stringify({ ...fields, ...invalid }));
  expect(onImport).not.toHaveBeenCalled();
  expect(screen.getByRole("status").textContent).toBeTruthy();
});
