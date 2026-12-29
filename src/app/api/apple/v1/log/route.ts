// Error messages that iPhones send about our passes.
export async function POST(request: Request) {
  const b = await request.json().catch(() => null);
  if (Array.isArray(b?.logs)) console.warn("Apple Wallet:", b.logs.slice(0, 5).join(" | ").slice(0, 500));
  return new Response(null, { status: 200 });
}
