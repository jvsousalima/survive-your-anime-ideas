# Survive Your ANIME Ideas — Layer 2 AI Edge Classifier

Cloudflare Worker (TypeScript) backing Layer 2 of `WordEngineService.luau` (`POST /classify`).

- Rejects unsafe/NSFW inputs server-side with `{"safe": false}`, causing the Roblox server to immediately swap to a safe Truck-kun fallback (`SafeFallback`).
- Supports optional OpenAI-compatible LLM classification (`LLM_API_KEY` secret) with strict `zod` JSON schema validation and a 2.2s timeout, falling back seamlessly to a deterministic bilingual EN/PT anime semantic classifier if no LLM key is configured.

## 3-Step Deploy Instructions

1. **Install dependencies:**
   ```bash
   cd backend/ai-classifier-worker
   npm install
   ```

2. **Set your shared API secret (and optional LLM API key):**
   ```bash
   npx wrangler secret put API_SECRET
   # Optional:
   npx wrangler secret put LLM_API_KEY
   ```

3. **Deploy to Cloudflare Workers & wire Roblox:**
   ```bash
   npx wrangler deploy
   ```
   Copy the deployed `https://<your-worker>.workers.dev/classify` URL into `GameConfig.AI_ENDPOINT_URL` (and matching secret into `GameConfig.AI_API_SECRET`) inside `src/shared/Config/GameConfig.luau`, and enable **Allow HTTP Requests** in Roblox Studio (`Game Settings -> Security`).

## Quick Local Verification

```bash
npm run typecheck
npx wrangler dev
curl -X POST http://127.0.0.1:8787/classify \
  -H "Content-Type: application/json" \
  -H "X-API-Secret: your-secret" \
  -d '{"word":"saitama sneeze","locale":"EN"}'
```
