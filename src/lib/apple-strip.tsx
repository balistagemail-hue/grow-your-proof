// The picture with the stamps in the middle of the Apple Wallet card.
import { ImageResponse } from "next/og";
import { PICTURES } from "./apple-pictures";
import type { Card } from "./store";

// Apple shows the strip at 375 x 123 points; scale 2 or 3 matches the phone's screen.
export async function stampStrip(card: Card, stamps: number, scale: 2 | 3) {
  const width = 375 * scale, height = 123 * scale;
  const rows = card.goal > 5 ? 2 : 1, cols = Math.ceil(card.goal / rows);
  const cell = Math.min((359 * scale) / cols, (115 * scale) / rows);
  const size = cell * 0.88;
  const picture = card.stamp || PICTURES[card.icon || ""] || PICTURES.coffee;
  const stamp = (i: number) => {
    const on = i < stamps, gift = i === card.goal - 1;
    return (
      <div key={i} style={{ display: "flex", alignItems: "center", justifyContent: "center", width: (359 * scale) / cols, height: cell }}>
        {on || gift ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img alt="" src={on ? picture : PICTURES.gift} width={size} height={size}
            style={{ objectFit: "contain", transform: `rotate(${on ? (i % 2 ? 5 : -5) : 0}deg)` }} />
        ) : (
          <div style={{ display: "flex", alignItems: "center", justifyContent: "center", width: size * 0.86, height: size * 0.86, borderRadius: size, border: `${1.5 * scale}px dashed ${card.accent}`, color: card.accent, fontSize: size * 0.3, opacity: 0.75 }}>
            {i + 1}
          </div>
        )}
      </div>
    );
  };
  const image = new ImageResponse(
    (
      <div style={{ display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", width: "100%", height: "100%", background: card.bg }}>
        {Array.from({ length: rows }, (_, r) => (
          <div key={r} style={{ display: "flex", justifyContent: "center" }}>
            {Array.from({ length: card.goal }, (_, i) => i).slice(r * cols, (r + 1) * cols).map(stamp)}
          </div>
        ))}
      </div>
    ),
    { width, height },
  );
  return Buffer.from(await image.arrayBuffer());
}
