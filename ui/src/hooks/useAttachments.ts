import { useState, type RefObject } from "react";
import { api } from "../api";
import { checkAttachment, toBase64, type Attachment } from "../lib/attachments";
import type { ToastKind } from "./useToasts";

/** Files attached to the next message. Images go only to vision rows; text
 * files must be text (no NUL bytes). */
export function useAttachments({
  locked,
  selection,
  botSession,
  vision,
  modelName,
  toast,
}: {
  locked: boolean;
  selection: RefObject<number>;
  botSession?: string;
  vision: boolean;
  modelName?: string;
  toast: (text: string, kind?: ToastKind) => void;
}) {
  const [attachments, setAttachments] = useState<Attachment[]>([]);

  async function attach(files: File[]) {
    if (locked) return;
    const ticket = selection.current;
    let images = attachments.filter((a) => a.kind === "image").length;
    for (const file of files) {
      const check = checkAttachment(file, { vision, images, modelName });
      if (!check.ok) {
        toast(check.error, "err");
        continue;
      }
      try {
        if (check.kind === "image") {
          images += 1;
          const encoded = await toBase64(file);
          if (ticket !== selection.current) return;
          const saved = await api.attachImage(file.name, encoded, botSession);
          if (ticket !== selection.current) return;
          const preview = URL.createObjectURL(file);
          setAttachments((prev) =>
            prev.some((a) => a.path === saved.path)
              ? prev
              : [
                  ...prev,
                  { path: saved.path, name: file.name, kind: "image", preview },
                ],
          );
        } else {
          const bytes = await file.arrayBuffer();
          if (ticket !== selection.current) return;
          let text: string;
          try {
            text = new TextDecoder("utf-8", { fatal: true }).decode(bytes);
          } catch {
            toast(`${file.name}: choose a UTF-8 text file.`, "err");
            continue;
          }
          const saved = await api.attach(file.name, text, botSession);
          if (ticket !== selection.current) return;
          setAttachments((prev) =>
            prev.some((a) => a.path === saved.path)
              ? prev
              : [
                  ...prev,
                  {
                    path: saved.path,
                    name: file.name,
                    kind: "text",
                    excerpt: saved.excerpt,
                  },
                ],
          );
        }
      } catch (e) {
        if (ticket !== selection.current) return;
        toast(String(e), "err");
      }
    }
  }

  function remove(path: string) {
    setAttachments((prev) => {
      const gone = prev.find((a) => a.path === path);
      if (gone?.preview) URL.revokeObjectURL(gone.preview);
      return prev.filter((a) => a.path !== path);
    });
  }

  return { attachments, setAttachments, attach, remove };
}
