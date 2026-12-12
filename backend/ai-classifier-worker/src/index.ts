import { z } from "zod";

export interface Env {
  API_SECRET?: string;
  LLM_API_KEY?: string;
  LLM_API_URL?: string;
  LLM_MODEL?: string;
}

const ARCHETYPES = [
  "ORBITAL_BEAM",
  "METEOR_BARRAGE",
  "ELEMENTAL_TSUNAMI",
  "HUNTER_TITAN",
  "SWARM_SUMMON",
  "DOMAIN_DOME",
  "GRAVITY_ANOMALY",
  "SLASH_STORM",
  "WEAPON_DROP",
  "CHAOS_RAIN",
  "SHOCKWAVE_NOVA",
  "TROLL_PHYSICS",
] as const;

const CATEGORIES = ["DIS", "DOM", "SUM", "WPN", "BUF", "MEM"] as const;

const RequestSchema = z.object({
  word: z.string().trim().min(1).max(48),
  locale: z.enum(["EN", "PT"]).optional().default("EN"),
});

const OutputSchema = z.object({
  safe: z.literal(true).optional().default(true),
  archetype: z.enum(ARCHETYPES),
  colorHex: z.string().regex(/^#[0-9A-Fa-f]{6}$/),
  secondaryHex: z.string().regex(/^#[0-9A-Fa-f]{6}$/),
  scale: z.number().min(0.7).max(1.6),
  speed: z.number().min(0.7).max(1.6),
  destructive: z.boolean(),
  category: z.enum(CATEGORIES),
  flavorEN: z.string().min(1).max(48),
  flavorPT: z.string().min(1).max(48),
});

type ClassifyOutput = z.infer<typeof OutputSchema>;
type ArchetypeId = (typeof ARCHETYPES)[number];
type CategoryId = (typeof CATEGORIES)[number];

const UNSAFE_PATTERNS: readonly RegExp[] = [
  /\b(nsfw|porn|hentai|nude|nudity|xxx|sex|erotic|gore)\b/i,
  /\b(fuck|shit|bitch|whore|slut|cunt|dick|cock|pussy|nigger|faggot|retard)\b/i,
  /\b(caralho|porra|puta|buceta|piroca|viado|arrombado|merda)\b/i,
  /\b(suicide|selfharm|kill\s*yourself|rape|molest|terrorism)\b/i,
];

interface SemanticRule {
  keywords: readonly string[];
  archetype: ArchetypeId;
  colorHex: string;
  secondaryHex: string;
  scale: number;
  speed: number;
  destructive: boolean;
  category: CategoryId;
}

const SEMANTIC_RULES: readonly SemanticRule[] = [
  {
    keywords: ["sneeze", "espirro", "punch", "soco", "one punch", "saitama", "nova", "shockwave", "explosion", "explosao", "nuke", "bomba", "smash"],
    archetype: "SHOCKWAVE_NOVA",
    colorHex: "#FFE600",
    secondaryHex: "#FF3B30",
    scale: 1.45,
    speed: 1.3,
    destructive: true,
    category: "DIS",
  },
  {
    keywords: ["laser", "beam", "kame", "final flash", "masenko", "cero", "getsuga", "lightning", "raio", "trovao", "chidori", "Plasma"],
    archetype: "ORBITAL_BEAM",
    colorHex: "#00E5FF",
    secondaryHex: "#FFFFFF",
    scale: 1.25,
    speed: 1.25,
    destructive: true,
    category: "DIS",
  },
  {
    keywords: ["meteor", "meteoro", "fire", "fogo", "flame", "chama", "inferno", "magma", "volcano", "lava", "sun", "sol", "amaterasu"],
    archetype: "METEOR_BARRAGE",
    colorHex: "#FF5500",
    secondaryHex: "#FFE600",
    scale: 1.3,
    speed: 1.15,
    destructive: true,
    category: "DIS",
  },
  {
    keywords: ["water", "agua", "tsunami", "ocean", "oceano", "sea", "mar", "wave", "onda", "shark", "tubarao", "ice", "gelo"],
    archetype: "ELEMENTAL_TSUNAMI",
    colorHex: "#00B4FF",
    secondaryHex: "#E0FFFF",
    scale: 1.35,
    speed: 1.2,
    destructive: true,
    category: "DIS",
  },
  {
    keywords: ["titan", "tita", "giant", "gigante", "coloss", "kaiju", "dragon", "dragao", "susanoo", "zilla", "golem", "mech"],
    archetype: "HUNTER_TITAN",
    colorHex: "#FF3B30",
    secondaryHex: "#FFD000",
    scale: 1.4,
    speed: 1.05,
    destructive: true,
    category: "SUM",
  },
  {
    keywords: ["shadow", "sombra", "arise", "army", "exercito", "clone", "swarm", "enxame", "ghost", "fantasma", "shikigami", "wolf"],
    archetype: "SWARM_SUMMON",
    colorHex: "#9D4EDD",
    secondaryHex: "#00E5FF",
    scale: 1.15,
    speed: 1.3,
    destructive: false,
    category: "SUM",
  },
  {
    keywords: ["domain", "dominio", "shrine", "void", "vazio", "barrier", "barreira", "bankai", "room", "realm", "arena"],
    archetype: "DOMAIN_DOME",
    colorHex: "#B84DFF",
    secondaryHex: "#FF2D75",
    scale: 1.35,
    speed: 1.0,
    destructive: true,
    category: "DOM",
  },
  {
    keywords: ["gravity", "gravidade", "moon", "lua", "black hole", "buraco negro", "space", "espaco", "orbit", "float", "tatsumaki"],
    archetype: "GRAVITY_ANOMALY",
    colorHex: "#7B2CBF",
    secondaryHex: "#00E5FF",
    scale: 1.25,
    speed: 1.1,
    destructive: false,
    category: "DOM",
  },
  {
    keywords: ["sword", "espada", "katana", "blade", "lamina", "slash", "corte", "zoro", "vergil", "bankai", "nichirin", "scissor"],
    archetype: "SLASH_STORM",
    colorHex: "#FF2D75",
    secondaryHex: "#FFFFFF",
    scale: 1.2,
    speed: 1.4,
    destructive: true,
    category: "DIS",
  },
  {
    keywords: ["weapon", "arma", "gun", "pistola", "hammer", "martelo", "axe", "machado", "spear", "lanca", "scythe", "foice", "bow"],
    archetype: "WEAPON_DROP",
    colorHex: "#00F0FF",
    secondaryHex: "#FFD000",
    scale: 1.1,
    speed: 1.15,
    destructive: false,
    category: "WPN",
  },
  {
    keywords: ["heal", "cura", "speed", "velocidade", "buff", "instinct", "instinto", "gear", "turbo", "god", "deus", "truck", "ramen"],
    archetype: "TROLL_PHYSICS",
    colorHex: "#00FF9D",
    secondaryHex: "#FFE600",
    scale: 1.1,
    speed: 1.25,
    destructive: false,
    category: "BUF",
  },
];

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type, X-API-Secret",
    },
  });
}

function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i += 1) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

function isWordSafe(word: string): boolean {
  const collapsed = word.replace(/[^a-zA-Z0-9\s]/g, " ");
  return !UNSAFE_PATTERNS.some((rx) => rx.test(word) || rx.test(collapsed));
}

function hashWord(word: string): number {
  let h = 2166136261;
  for (let i = 0; i < word.length; i += 1) {
    h ^= word.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return h >>> 0;
}

function classifyDeterministic(word: string): ClassifyOutput {
  const lower = word.toLowerCase();
  const upperTitle = word.toUpperCase().slice(0, 26);

  for (const rule of SEMANTIC_RULES) {
    if (rule.keywords.some((kw) => lower.includes(kw.toLowerCase()))) {
      return OutputSchema.parse({
        safe: true,
        archetype: rule.archetype,
        colorHex: rule.colorHex,
        secondaryHex: rule.secondaryHex,
        scale: rule.scale,
        speed: rule.speed,
        destructive: rule.destructive,
        category: rule.category,
        flavorEN: `${upperTitle} UNLEASHED!`.slice(0, 48),
        flavorPT: `${upperTitle} LIBERADO!`.slice(0, 48),
      });
    }
  }

  const h = hashWord(lower);
  const arch = ARCHETYPES[h % ARCHETYPES.length];
  const palettes: readonly [string, string][] = [
    ["#00E5FF", "#FFFFFF"],
    ["#FF2D75", "#FFD000"],
    ["#A838FF", "#00F5FF"],
    ["#FF5E1A", "#FFE600"],
    ["#38FF7A", "#00B8FF"],
    ["#FF3B30", "#FFD000"],
  ];
  const [colorHex, secondaryHex] = palettes[(h >>> 4) % palettes.length];
  const destructive =
    arch === "ORBITAL_BEAM" ||
    arch === "METEOR_BARRAGE" ||
    arch === "SHOCKWAVE_NOVA" ||
    arch === "SLASH_STORM" ||
    arch === "ELEMENTAL_TSUNAMI";

  const category: CategoryId =
    arch === "DOMAIN_DOME" || arch === "GRAVITY_ANOMALY"
      ? "DOM"
      : arch === "HUNTER_TITAN" || arch === "SWARM_SUMMON"
        ? "SUM"
        : arch === "WEAPON_DROP"
          ? "WPN"
          : arch === "CHAOS_RAIN" || arch === "TROLL_PHYSICS"
            ? "MEM"
            : "DIS";

  return OutputSchema.parse({
    safe: true,
    archetype: arch,
    colorHex,
    secondaryHex,
    scale: Number((0.95 + ((h % 45) / 100)).toFixed(2)),
    speed: Number((0.95 + (((h >>> 8) % 45) / 100)).toFixed(2)),
    destructive,
    category,
    flavorEN: `${upperTitle} MANIFESTS!`.slice(0, 48),
    flavorPT: `${upperTitle} MANIFESTA!`.slice(0, 48),
  });
}

async function classifyWithLLM(
  word: string,
  locale: "EN" | "PT",
  env: Env
): Promise<{ safe: false } | ClassifyOutput | null> {
  if (!env.LLM_API_KEY) return null;

  const url = env.LLM_API_URL || "https://api.openai.com/v1/chat/completions";
  const model = env.LLM_MODEL || "gpt-4o-mini";
  const controller = new AbortController();
  const timeoutId = setTimeout(() => controller.abort(), 2200);

  try {
    const systemPrompt = [
      "You classify player-typed anime attack/meme ideas for an all-ages Roblox survival arena.",
      'If the input contains profanity, sexual content, slurs, or self-harm, return strictly {"safe":false}.',
      `Otherwise return strictly valid JSON matching: {"safe":true,"archetype":one of [${ARCHETYPES.join(",")}],"colorHex":"#RRGGBB","secondaryHex":"#RRGGBB","scale":0.7..1.6,"speed":0.7..1.6,"destructive":boolean,"category":one of [${CATEGORIES.join(",")}],"flavorEN":"<=48 chars","flavorPT":"<=48 chars"}.`,
    ].join(" ");

    const res = await fetch(url, {
      method: "POST",
      signal: controller.signal,
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${env.LLM_API_KEY}`,
      },
      body: JSON.stringify({
        model,
        temperature: 0.4,
        max_tokens: 220,
        response_format: { type: "json_object" },
        messages: [
          { role: "system", content: systemPrompt },
          { role: "user", content: JSON.stringify({ word, locale }) },
        ],
      }),
    });

    if (!res.ok) return null;
    const payload = (await res.json()) as {
      choices?: Array<{ message?: { content?: string } }>;
    };
    const rawContent = payload.choices?.[0]?.message?.content;
    if (!rawContent) return null;

    const parsed = JSON.parse(rawContent) as Record<string, unknown>;
    if (parsed.safe === false) {
      return { safe: false };
    }
    const validated = OutputSchema.safeParse(parsed);
    return validated.success ? validated.data : null;
  } catch {
    return null;
  } finally {
    clearTimeout(timeoutId);
  }
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method === "OPTIONS") {
      return jsonResponse({ ok: true }, 204);
    }

    const { pathname } = new URL(request.url);
    if (request.method === "GET" && (pathname === "/health" || pathname === "/")) {
      return jsonResponse({ ok: true, service: "syai-ai-classifier" });
    }

    if (request.method !== "POST" || (pathname !== "/classify" && pathname !== "/")) {
      return jsonResponse({ error: "Not Found" }, 404);
    }

    if (env.API_SECRET && env.API_SECRET.length > 0) {
      const providedSecret = request.headers.get("X-API-Secret") ?? "";
      if (!constantTimeEqual(providedSecret, env.API_SECRET)) {
        return jsonResponse({ error: "Unauthorized" }, 401);
      }
    }

    let rawJson: unknown;
    try {
      rawJson = await request.json();
    } catch {
      return jsonResponse({ error: "Invalid JSON body" }, 400);
    }

    const reqParsed = RequestSchema.safeParse(rawJson);
    if (!reqParsed.success) {
      return jsonResponse({ error: "Invalid request schema" }, 400);
    }

    const { word, locale } = reqParsed.data;
    if (!isWordSafe(word)) {
      return jsonResponse({ safe: false }, 200);
    }

    const llmResult = await classifyWithLLM(word, locale, env);
    if (llmResult) {
      return jsonResponse(llmResult, 200);
    }

    return jsonResponse(classifyDeterministic(word), 200);
  },
};
