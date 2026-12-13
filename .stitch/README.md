# Stitch Loop — Rychlý průvodce propojením (RunCyra Athletics)

Tento projekt má nyní připravené **obě vrstvy Stitch Loop**:
1. **Lokální `stitch-loop` + `design-md` skill + Stitch MCP** (iterativní generování obrazovek přes agenta).
2. **Cloudový Google Stitch Loop** napojený na GitHub repozitář `pavelnovosad/Runcyra`.

---

## 1. Dokončení lokálního Stitch MCP (API klíč)

V konfiguračních souborech byl zaregistrován MCP server `stitch` (`https://stitch.googleapis.com/mcp`):
- Globální konfigurace Antigravity: `~/.gemini/config/mcp_config.json` (placeholder `YOUR_STITCH_API_KEY`)
- Projektová konfigurace: `.mcp.json` (čte proměnnou prostředí `${STITCH_API_KEY}`)

### Kroky pro zprovoznění:
1. Vygeneruj si **Stitch API klíč** v nastavení svého účtu na [stitch.withgoogle.com](https://stitch.withgoogle.com) (Settings → API Keys).
2. Doplň klíč:
   - Buď v `~/.gemini/config/mcp_config.json` nahraď `YOUR_STITCH_API_KEY` svým skutečným klíčem (tento soubor je mimo git repozitář).
   - A/nebo nastav `export STITCH_API_KEY="tvuj_klic"` ve svém `~/.zshrc` (`.mcp.json` pak nikdy neobsahuje tajný klíč).
3. V Antigravity obnov MCP servery přes **Additional Options (...) > MCP Servers**.

---

## 2. Spuštění lokální smyčky (`stitch-loop`)

Struktura v `.stitch/` je připravena podle oficiálního schématu `google-labs-code/stitch-skills`:
- `.stitch/DESIGN.md` — Vizuální systém RunCyra (*Cyber-Athletics Luxury*) + Section 6 prompt blok.
- `.stitch/SITE.md` — Vize projektu, sitemapa a backlog obrazovek.
- `.stitch/next-prompt.md` — První štafeta (*baton*) pro vygenerování úvodního dashboardu `today`.
- `.stitch/metadata.json` — Evidence Stitch `projectId` a vygenerovaných obrazovek.

Pro spuštění první iterace napiš agentovi:
> *"Spusť stitch-loop podle `.stitch/next-prompt.md` a vygeneruj první obrazovku přes Stitch MCP."*

*(Pokud budeš chtít kdykoliv synchronizovat `DESIGN.md` přímo z existující obrazovky ve Stitch, použij skill `design-md`.)*

---

## 3. Napojení Cloudového Google Stitch Loop (GitHub `pavelnovosad/Runcyra`)

Pro autonomního 24/7 produktového agenta (automatické PR pro optimalizace UI, přístupnosti a bezpečnosti):
1. Otevři [stitch.withgoogle.com](https://stitch.withgoogle.com) a přihlas se Google účtem.
2. Vytvoř nebo otevři projekt **RunCyra Athletics** a v sekci **Integrations / GitHub** připoj repozitář **`pavelnovosad/Runcyra`**.
3. Doporučené cíle smyček (*Loops*) pro tento repozitář:
   - **Accessibility & Cyber-Athletics Design Compliance** (kontrola WCAG AA a `design-system/runcyra-athletics/MASTER.md` tokenů).
   - **Security Hardening** (návaznost na `backend/test/astQueryAudit.test.js`, `fuzzSecurity.test.js` a `scripts/build_release.sh`).
   - **Telemetry / Performance** (rychlost Flutter a Express endpointů).
4. *(Volitelně)* Jakmile projekt v Stitch webu vytvoříš, můžeš jeho číselné `Project ID` z URL (`https://stitch.withgoogle.com/projects/<ID>`) zapsat do `.stitch/metadata.json` a `.stitch/SITE.md`, aby lokální `stitch-loop` pracoval se stejným projektem.
