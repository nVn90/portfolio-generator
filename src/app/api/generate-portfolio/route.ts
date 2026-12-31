import { NextRequest, NextResponse } from "next/server";
import { v4 as uuidv4 } from "uuid";
import { savePortfolio, getPortfolio } from "@/lib/storage";
import { THEME_MAP } from "@/lib/themes";
import { LAYOUT_MAP } from "@/lib/layouts";
import type { LayoutId, PortfolioData, ThemeId } from "@/types";

export const runtime = "nodejs";
const MAX_PAYLOAD_BYTES = 512 * 1024;

function getRequestOrigin(request: NextRequest): string {
  const configured = process.env.APP_URL || process.env.NEXT_PUBLIC_APP_URL;
  if (configured) return configured.replace(/\/$/, "");
  const proto = request.headers.get("x-forwarded-proto") ?? "http";
  const host = request.headers.get("x-forwarded-host") ?? request.headers.get("host") ?? "localhost:3000";
  return `${proto}://${host}`;
}

export async function POST(request: NextRequest) {
  try {
    const rawBody = await request.text();
    if (Buffer.byteLength(rawBody, "utf-8") > MAX_PAYLOAD_BYTES) {
      return NextResponse.json(
        { error: "Payload too large." },
        { status: 413 }
      );
    }

    const body = JSON.parse(rawBody);
    const { resume, themeId, layoutId } = body ?? {};

    if (!resume || typeof resume !== "object" || !themeId || !layoutId) {
      return NextResponse.json(
        { error: "Missing required fields: resume, themeId, layoutId" },
        { status: 400 }
      );
    }

    if (!(themeId in THEME_MAP)) {
      return NextResponse.json(
        { error: "Invalid themeId." },
        { status: 400 }
      );
    }

    if (!(layoutId in LAYOUT_MAP)) {
      return NextResponse.json(
        { error: "Invalid layoutId." },
        { status: 400 }
      );
    }

    const portfolioData: PortfolioData = {
      id: uuidv4(),
      resume,
      themeId: themeId as ThemeId,
      layoutId: layoutId as LayoutId,
      createdAt: new Date().toISOString(),
    };

    await savePortfolio(portfolioData);

    const appUrl = getRequestOrigin(request);

    return NextResponse.json({
      id: portfolioData.id,
      url: `${appUrl}/portfolio/${portfolioData.id}`,
    });
  } catch (error) {
    const message = error instanceof Error ? error.message : "Unknown error occurred";
    console.error("[generate-portfolio]", error);
    return NextResponse.json({ error: message }, { status: 500 });
  }
}

export async function GET(request: NextRequest) {
  try {
    const id = request.nextUrl.searchParams.get("id");

    if (!id) {
      return NextResponse.json({ error: "Missing id parameter" }, { status: 400 });
    }

    const portfolio = await getPortfolio(id);

    if (!portfolio) {
      return NextResponse.json(
        { error: "Portfolio not found. It may have expired." },
        { status: 404 }
      );
    }

    return NextResponse.json(portfolio);
  } catch (error) {
    const message = error instanceof Error ? error.message : "Unknown error occurred";
    console.error("[generate-portfolio GET]", error);
    return NextResponse.json({ error: message }, { status: 500 });
  }
}
