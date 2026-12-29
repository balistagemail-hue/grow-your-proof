// The picture of a business in the wallets: its own logo, or else its first letter.
import { ImageResponse } from "next/og";
import type { Card } from "./store";

export async function businessLogo(card: Card, size: number) {
  const image = new ImageResponse(
    (
      <div style={{ display: "flex", alignItems: "center", justifyContent: "center", width: "100%", height: "100%", background: card.logo ? "#fff" : card.accent }}>
        {card.logo ? (
          // Wallets may cut the corners off, so the logo keeps some air around it.
          // eslint-disable-next-line @next/next/no-img-element
          <img alt="" src={card.logo} width={size * 0.74} height={size * 0.74} style={{ objectFit: "contain" }} />
        ) : (
          <div style={{ display: "flex", color: "#fff", fontSize: size * 0.55 }}>{Array.from(card.business)[0]?.toUpperCase()}</div>
        )}
      </div>
    ),
    { width: size, height: size },
  );
  return Buffer.from(await image.arrayBuffer());
}
