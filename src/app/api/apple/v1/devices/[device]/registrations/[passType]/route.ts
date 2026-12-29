// An iPhone asks which of its passes changed.
import { store } from "@/lib/store";

export async function GET(request: Request, { params }: { params: Promise<{ device: string }> }) {
  const { device } = await params;
  const since = Number(new URL(request.url).searchParams.get("passesUpdatedSince")) || 0;
  const changed = (await store.listMembersByDevice(device)).filter((m) => (m.updatedAt || m.createdAt) > since);
  if (!changed.length) return new Response(null, { status: 204 });
  return Response.json({
    serialNumbers: changed.map((m) => m.token),
    lastUpdated: String(Math.max(...changed.map((m) => m.updatedAt || m.createdAt))),
  });
}
