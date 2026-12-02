import { centeredFrame, type AvatarFrame } from "../lib/botAvatar";

type Props = {
  value: AvatarFrame;
  image: HTMLImageElement;
  disabled: boolean;
  onChange: (frame: AvatarFrame) => void;
  onDiscard: () => void;
};

export function BotAvatarFraming({
  value,
  image,
  disabled,
  onChange,
  onDiscard,
}: Props) {
  const side = Math.min(image.naturalWidth, image.naturalHeight) / value.zoom;
  return (
    <fieldset className="bot-frame-controls" disabled={disabled}>
      <legend>Photo framing</legend>
      <label>
        Zoom
        <input
          type="range"
          min={100}
          max={400}
          step={5}
          value={Math.round(value.zoom * 100)}
          aria-valuetext={Math.round(value.zoom * 100) + "%"}
          onChange={(e) =>
            onChange({ ...value, zoom: Number(e.target.value) / 100 })
          }
        />
        <span aria-hidden="true">{Math.round(value.zoom * 100)}%</span>
      </label>
      {(["x", "y"] as const).map((axis) => {
        const horizontal = axis === "x";
        const movable =
          (horizontal ? image.naturalWidth : image.naturalHeight) > side;
        return (
          <label key={axis}>
            {horizontal ? "Horizontal position" : "Vertical position"}
            <input
              type="range"
              min={0}
              max={100}
              step={1}
              value={value[axis]}
              disabled={!movable}
              title={movable ? undefined : "Zoom in to adjust this axis"}
              aria-valuetext={value[axis] + "%"}
              onChange={(e) =>
                onChange({ ...value, [axis]: Number(e.target.value) })
              }
            />
            <span aria-hidden="true">{value[axis]}%</span>
          </label>
        );
      })}
      <div className="bot-frame-actions">
        <button
          type="button"
          className="ghost"
          onClick={() => onChange(centeredFrame)}
        >
          Reset crop
        </button>
        <button type="button" className="ghost" onClick={onDiscard}>
          Discard crop
        </button>
      </div>
    </fieldset>
  );
}
