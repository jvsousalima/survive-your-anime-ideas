# Survive Your ANIME Ideas — Build Summary & Publish Guide

Autonomous execution of **Phases 0 through 8** completed with Verification **Gates 0 through 8** passed across Rojo 7.7.1, Roblox Studio MCP Playtests, Python QA checks, TypeScript (`tsc --noEmit`), and Blender 5.3.0 CLI export.

---

## 1. Architecture & Verified Systems

| Phase | Deliverable | Verification Gate Result |
| --- | --- | --- |
| **Phase 0** | Rojo 7.7.1 layout (`default.project.json`), Dark Cinematic Lighting (`ClockTime = 18.6`, `AnimeBloom`, `AnimeCC`, `AnimeAtmosphere`), R6 `StarterCharacter`, IAS `GameplayContext` (`SprintAction`, `DashAction`, `AttackAction`), folders under `Workspace`, `ServerStorage`, `ReplicatedStorage` | **Gate 0 PASSED** (`rojo.exe build -o build.rbxlx` exit 0; hierarchy verified) |
| **Phase 1** | `GameConfig`, `MonetizationConfig`, `PassivesConfig`, `MetaWordsConfig`, `Strings` (`EN`/`PT`), `Remotes`, `FuzzyMatch`, `AssetOverride`, session-locked `DataService`, PvP/Shield `CombatService`, `MovementController` (Dash/Sprint/stamina), `CameraController` | **Gate 1 PASSED** (R6 spawn, stamina drain/regen `100 -> 72 -> 81.9`, 0 console errors) |
| **Phase 2** | `LobbySanctuary` at `(0, 600, 0)` (8 spawns, glass observation floor, 3 VotePads, GachaShrine, GrimoireStand, LobbyLeaderboard, 3-checkpoint `TrainingObby`), 3 destructible maps (`ShibuyaNeonDistrict`, `TournamentOfRealms`, `HiddenShinobiVillage`, 24 spawns each), `MapService`, `DestructionService`, `VFXController` | **Gate 2 PASSED** (fracture & full chunk restoration across all 3 maps, `ClientDebrisPoolCount=36`) |
| **Phase 3** | 3-Layer Hybrid Word Engine (`WordEngineService`: `TextService:FilterStringAsync` -> Exact/Substring/Levenshtein -> AI Edge hook -> 12-Archetype Procedural Composer), **68 words across 14 categories/franchises** (`389` unique normalized aliases), modular `Disasters`/`Domains`/`Summons`/`Weapons`/`Buffs`/`Memes`, `EventOrchestrator`, `tools/qa/validate_dictionary.py` | **Gate 3 PASSED** (`validate_dictionary.py`: 0 errors, `104 EN` / `104 PT` keys at 100% parity; 9/9 test words resolved across all layers) |
| **Phase 4** | 40-player Lobby / 20-player fair-priority `MatchService` (`ALLOW_SOLO_TEST = true`), 7 `/meta` commands (`MetaCommandService`), 4 multi-phase Bosses (`BossModules`: `CursedKing`, `AzureSkyDragon`, `ColossalSteamTitan`, `MonarchOfShadows`) & `BossService` | **Gate 4 PASSED** (full match loop, `/awaken`, `/ger`, Boss defeat, `Wins` + `BossKills` + clean arena reset) |
| **Phase 5** | Dark Tactical Manga `AnimeChaosUI` (`UIController` + 7 views: `HUDView`, `WordRevealBanner`, `MapVoteView`, `GrimoireView`, `GachaShopView`, `BossHealthView`, `SpectateGhostView`), `GachaGrimoireService`, `LobbyService` (`Ghosts` collision group + 3 Ghost Troll actions), `MonetizationService` (idempotent `ProcessReceipt` + Studio Mock Shop) | **Gate 5 PASSED** (live EN/PT UI switching, Gacha spin/equip, Mock purchases, Obby reward, Ghost collision/Jumpscare, visual UI audit, 0 script errors) |
| **Phase 6** | Cloudflare Worker AI Edge Classifier (`backend/ai-classifier-worker/`) with `zod` request/output validation, `X-API-Secret` auth, NSFW/profanity rejection (`{"safe": false}` -> `SafeFallback` Truck-kun), optional OpenAI-compatible LLM + deterministic semantic fallback | **Gate 6 PASSED** (`npm.cmd install` & `npx.cmd tsc --noEmit` exit 0, 0 TS errors) |
| **Phase 7** | Blender 5.3.0 headless script (`tools/blender/generate_anime_assets.py`) exporting 8 low-poly `.fbx` models into `assets/blender_exports/` + `tools/blender/export_manifest.json` matching `AssetOverride.KnownKeys` | **Gate 7 PASSED** (Blender 5.3.0 exit 0, all 8 `.fbx` exported between `96` and `876` tris, strictly `< 6,000`) |
| **Phase 8** | End-to-end 8-event chaos stress test (`santuario`, `mahoraga`, `hollow purple`, `madara`, `truck-kun`, `enma`, `ultra instinct`, `cosmic ninja toaster`) + `AzureSkyDragon` Boss + `/ger` + `/isekai` map swap + Boss defeat + full cleanup | **Gate 8 PASSED** (`Peak=8`, `Ger=true(7)`, `Isekai=true(TournamentOfRealms)`, `CleanMap=0`, `CleanEvt=0`, `ActiveAfter=0`, `BossAfter=false`, 0 project script errors) |

---

## 2. Monetization Placeholder IDs (`src/shared/Config/MonetizationConfig.luau`)

Create these Gamepasses and Developer Products in the Roblox Creator Dashboard, replace each `Id = 0` in `src/shared/Config/MonetizationConfig.luau`, and set `MonetizationConfig.ALLOW_STUDIO_MOCK_PURCHASES = false` before publishing live:

| Key | Kind | Placeholder `Id` | Target Robux Price |
| --- | --- | --- | --- |
| `TWO_WORDS` | Gamepass | `0` | `299 R$` |
| `VIP` | Gamepass | `0` | `399 R$` |
| `DOUBLE_VOTE` | Gamepass | `0` | `99 R$` |
| `SUMMON_BOSS` | DevProduct | `0` | `149 R$` |
| `TRIGGER_CHAOS` | DevProduct | `0` | `99 R$` |
| `FORCE_WRITER` | DevProduct | `0` | `49 R$` |
| `SPIN_PACK_5` | DevProduct | `0` | `79 R$` |
| `CASH_PACK_1K` | DevProduct | `0` | `59 R$` |

---

## 3. Blender `.fbx` Import Guide (`ReplicatedStorage/Assets/BlenderModels`)

All event and map scripts call `AssetOverride.GetModel(key, buildProceduralFn)`, so the game runs procedurally out of the box and automatically upgrades when you import the exported `.fbx` files:

1. In Roblox Studio, open **Asset Manager** -> **Import 3D** and select all 8 files in `assets/blender_exports/`.
2. Move/import each resulting `Model` or `MeshPart` into `ReplicatedStorage -> Assets -> BlenderModels`.
3. Rename each imported asset to match its exact `AssetOverride.KnownKeys` key:

| Imported `.fbx` File | Exact Studio Name in `BlenderModels` | Verified Triangles (`export_manifest.json`) | File Size (bytes) |
| --- | --- | --- | --- |
| `torii_gate_shrine.fbx` | `ToriiGateShrine` | `284` | `19,756` |
| `pagoda_roof_tier.fbx` | `PagodaRoofTier` | `136` | `19,500` |
| `truck_kun.fbx` | `TruckKun` | `428` | `23,660` |
| `anime_katana.fbx` | `AnimeKatana` | `164` | `19,772` |
| `demon_greatsword.fbx` | `DemonGreatsword` | `104` | `17,980` |
| `floating_obelisk.fbx` | `FloatingObelisk` | `96` | `17,964` |
| `cursed_wheel.fbx` | `CursedWheel` | `876` | `25,340` |
| `colossal_crown_mask.fbx` | `ColossalCrownMask` | `144` | `18,732` |

---

## 4. Optional TypeScript AI Classifier Worker Deployment (3 Steps)

If `GameConfig.AI_ENDPOINT_URL == ""`, Layer 2 skips in `0ms` and routes unknown words straight to the Layer 3 Procedural Composer (`Archetypes.luau`). To enable the Cloudflare Worker:

1. **Install dependencies:**
   ```bash
   cd backend/ai-classifier-worker
   npm install
   ```
2. **Set secrets (`API_SECRET` required; `LLM_API_KEY` optional):**
   ```bash
   npx wrangler secret put API_SECRET
   # Optional (uses OpenAI-compatible chat completions if set):
   npx wrangler secret put LLM_API_KEY
   ```
3. **Deploy & configure Roblox:**
   ```bash
   npx wrangler deploy
   ```
   Paste the deployed `https://<your-worker>.workers.dev/classify` URL into `GameConfig.AI_ENDPOINT_URL` and matching secret into `GameConfig.AI_API_SECRET` inside `src/shared/Config/GameConfig.luau`.

---

## 5. Final Roblox Studio Publishing Checklist

- **Input Action System:** Ensure `Workspace.PlayerScriptsUseInputActionSystem` is set to `Enabled` so Roblox uses the IAS `GameplayContext` bindings (`ReplicatedStorage/Inputs/GameplayContext`).
- **Studio Security Settings (`Game Settings -> Security`):**
  - Enable **Enable Studio Access to API Services** (for live `DataStoreService` persistence in Studio).
  - Enable **Allow HTTP Requests** if deploying the Cloudflare AI Worker.
- **Monetization:** Populate real IDs and set `MonetizationConfig.ALLOW_STUDIO_MOCK_PURCHASES = false`.
- **Save & Publish:** Save `Place1` (`File -> Save to Roblox` / `.rbxl`) so Studio's `Lobby`, `ServerStorage.Maps`, `Lighting`, `StarterCharacter`, and `Inputs` tree persist alongside `rojo.exe serve` / `build.rbxlx`.
- **Re-validation Commands:**
  - `python tools/qa/validate_dictionary.py`
  - `.\rojo.exe build -o build.rbxlx`
