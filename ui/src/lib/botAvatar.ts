export const MAX_AVATAR_CHARS = 65_536;
const jpegPrefix = "data:image/jpeg;base64,";
const portraitSize = 160;

// Read the encoded dimensions before handing a potentially large bitmap to
// the decoder. JPEG metadata can precede the frame header.
function jpegDimensions(bytes: Uint8Array) {
  if (bytes[0] !== 0xff || bytes[1] !== 0xd8) return;
  const word = (i: number) => bytes[i] * 256 + bytes[i + 1];
  let at = 2;
  while (at + 3 < bytes.length && bytes[at] === 0xff) {
    while (bytes[at] === 0xff) at++;
    const marker = bytes[at++];
    if (marker === 0xda || marker === 0xd9) return;
    const length = word(at);
    if (length < 2 || at + length > bytes.length) return;
    if (
      marker >= 0xc0 &&
      marker <= 0xcf &&
      ![0xc4, 0xc8, 0xcc].includes(marker)
    ) {
      if (length >= 8) return { width: word(at + 5), height: word(at + 3) };
      return;
    }
    at += length;
  }
}

function pngDimensions(bytes: Uint8Array) {
  const signature = [
    137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82,
  ];
  if (bytes.length < 24 || !signature.every((value, i) => bytes[i] === value))
    return;
  const header = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  return { width: header.getUint32(16), height: header.getUint32(20) };
}

export function isBotAvatarImage(value: unknown): value is string {
  if (
    typeof value !== "string" ||
    value.length > MAX_AVATAR_CHARS ||
    !value.startsWith(jpegPrefix + "/9j/")
  )
    return false;
  const encoded = value.slice(jpegPrefix.length);
  if (encoded.length % 4 !== 0 || !/^[A-Za-z0-9+/]+={0,2}$/.test(encoded))
    return false;
  const binary = atob(encoded);
  if (!binary.endsWith("\xff\xd9") || !binary.includes("\xff\xda"))
    return false;
  const size = jpegDimensions(
    Uint8Array.from(binary, (ch) => ch.charCodeAt(0)),
  );
  return (
    !!size &&
    size.width > 0 &&
    size.width <= 256 &&
    size.height > 0 &&
    size.height <= 256
  );
}

export const centeredFrame = { zoom: 1, x: 50, y: 50 };
export type AvatarFrame = typeof centeredFrame;

export async function openBotAvatar(
  source: File | string,
): Promise<HTMLImageElement> {
  let url: string;
  if (typeof source === "string") {
    if (!isBotAvatarImage(source))
      throw Error("Choose a valid saved bot photo.");
    url = source;
  } else {
    if (source.size === 0 || source.size >= 25_000_000) {
      throw Error("Choose a PNG or JPEG smaller than 25 MB.");
    }
    if (source.type && !["image/jpeg", "image/png"].includes(source.type))
      throw Error("Choose a valid PNG or JPEG image.");
    const bytes = new Uint8Array(await source.arrayBuffer());
    const size = jpegDimensions(bytes) || pngDimensions(bytes);
    if (!size || !size.width || !size.height)
      throw Error("Choose a valid PNG or JPEG image.");
    if (size.width * size.height > 32_000_000)
      throw Error("Choose an image with 32 megapixels or fewer.");
    url = URL.createObjectURL(source);
  }
  const image = new Image();
  try {
    image.src = url;
    await image.decode();
    if (
      !image.naturalWidth ||
      !image.naturalHeight ||
      image.naturalWidth * image.naturalHeight > 32_000_000
    )
      throw Error("Choose a decodable image with 32 megapixels or fewer.");
    return image;
  } finally {
    if (typeof source !== "string") URL.revokeObjectURL(url);
  }
}

export function cropBotAvatar(image: HTMLImageElement, frame: AvatarFrame) {
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = portraitSize;
  const context = canvas.getContext("2d");
  if (!context) throw Error("The image editor is unavailable.");
  const { naturalWidth: width, naturalHeight: height } = image;
  const side = Math.min(width, height) / frame.zoom;
  context.fillStyle = "#ffffff";
  context.fillRect(0, 0, portraitSize, portraitSize);
  context.drawImage(
    image,
    ((width - side) * frame.x) / 100,
    ((height - side) * frame.y) / 100,
    side,
    side,
    0,
    0,
    portraitSize,
    portraitSize,
  );
  const photo = canvas.toDataURL("image/jpeg", 0.82);
  if (!isBotAvatarImage(photo))
    throw Error("The image could not be saved as an avatar.");
  return photo;
}
