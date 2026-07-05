# local_ai_web_scrapper

A Flutter **metal sales-lead finder & outreach tool** for **mobile, macOS and
Windows**. An **autonomous agent** scrapes a website, *navigates the site
itself* — following the most promising offer / product / contact / about pages —
to assemble sales leads for a steel/metal trading business (e.g. the range of
[stanhandel.pl](https://stanhandel.pl)), then **drafts and sends outreach
emails** to those leads with the help of AI.

There is a **single input**: the **website to prospect** (a prospect, competitor
or marketplace). No query needed — the agent already knows it's hunting for metal
leads.

## Cross-platform architecture

The app runs everywhere from one codebase. Two capabilities are abstracted
behind interfaces so the right backend is chosen per platform / per tier:

### Page fetching — `PageFetcher` (`lib/services/fetching/`)
- **Android / iOS** → `MobilePageFetcher` (on-device
  [`flutter_scrapper`](https://pub.dev/packages/flutter_scrapper)).
- **macOS / Windows / Linux** → `HttpPageFetcher` (plain `http` + `html`),
  because `flutter_scrapper` is mobile-only.
- `createPageFetcher()` picks automatically; `ScraperAgent` depends only on the
  interface, so the crawl logic is identical on every platform.

### AI — `LlmProvider` (`lib/services/ai/`)
A swappable AI layer used for **email drafting** (and extendable to extraction /
qualification):
- `HeuristicProvider` — fully **on-device**, $0, private, offline. The default
  free tier and the always-available fallback.
- `FirebaseAiProvider` — **Firebase AI Logic (Gemini Flash)**, cheap and
  strongly multilingual (Polish + English). Enabled only when Firebase is
  configured *and* the user turns on “Use cloud AI” in Settings.
- `AiProviderFactory.draft(...)` prefers the cloud provider when available and
  **falls back to the offline provider on any error**, so drafting never fails.

> Configuring Firebase (a `GoogleService-Info.plist` / `google-services.json`
> and `flutterfire configure`) is optional — without it the app simply stays
> offline-only. Firebase requires **iOS 15+** (already set in `ios/Podfile`).

## Outreach

The **Outreach** tab turns contactable leads into emails:
- **Contacts** — every lead that has an email address, ready to draft.
- **Drafts** — AI-generated emails with review/edit, status and analytics
  (drafted / sent / replied counters).
- Each draft is generated from the lead + your **Sender profile** (Settings →
  Sender: company, offer blurb, signature, tone, language, cloud-AI toggle),
  reviewed in the editor, then **sent via your mail app** (`mailto:`). Every
  generated email includes a mandatory **opt-out line** for compliance.

Persistence (ObjectBox) is extended with `SenderProfileEntity`,
`EmailDraftEntity` and `OutreachEventEntity` for drafts and tracking.


For every page it builds a structured **lead** answering:

- **What** they offer / would buy (the products),
- **how much** (prices) and **how many** (quantities),
- **company & contact** (name, emails, phones), and
- **which StanHandel-relevant industries** they fit (construction, fabrication,
  fencing, automotive, agriculture, HVAC, …).

Each lead is shown as a card with the headline facts, and is **expandable** for
the full product list, all prices/quantities, contacts, industries, an excerpt
and the source URL. All text is cleaned of HTML before display.

## App structure

The app is a three-tab shell (StanHandel-styled: red brand accent over steel
greys) with **on-device persistence via [ObjectBox](https://pub.dev/packages/objectbox)**
— sites, leads and settings all survive restarts.

- **Sites** (`lib/pages/sites_page.dart`) — the home page: a managed list of
  target websites. Add new sites, then launch a prospecting run per site. Each
  row shows a status icon — *not searched yet*, *completed* (with lead count),
  *needs action* (the agent is asking to pivot, or found nothing), or *error* —
  and a run/re-run button.
- **Leads** (`lib/pages/leads_page.dart`) — every lead found across all runs,
  aggregated into one strongest-first, filterable list (with a contacts-only
  toggle).
- **Settings** (`lib/pages/settings_page.dart`) — edit the two pieces of domain
  knowledge the relevance model uses: the **buyer industries** it recognises
  (label + trigger words) and the **seed queries** it fires through a site's
  search bar (reorderable, toggleable). *Restore defaults* re-seeds both.

Running a site opens `lib/pages/site_run_page.dart`, which streams the live
agent trace, shows the resulting leads, and persists them.


## How the agent works

The agent performs a **best-first crawl** of the site:

1. Loads the seed page with [`flutter_scrapper`](https://pub.dev/packages/flutter_scrapper).
2. Assembles a lead from the page (products, prices, quantities, contacts,
   industries) using the on-device [`RelevanceModel`](lib/services/relevance_model.dart).
3. Parses every on-site link (with the `html` package) and scores it by
   **lead affinity** (offer/product/contact/industry signals), then **queues the
   best links**.
4. Repeatedly visits the highest-scoring queued page until it runs out of page
   budget (slider, 1–15 pages), stopping early once it has several solid leads
   with contacts.
5. Stays on the same domain and never revisits a page.

Every action (`Visiting…`, `Found lead…`, `Queued…`, `Skipping…`) streams into
the UI in real time.

| Layer | File | Responsibility |
| --- | --- | --- |
| UI shell | `lib/main.dart` | Bootstraps ObjectBox and the three-tab navigation shell. |
| UI – Sites | `lib/pages/sites_page.dart` | Manage target sites, per-site run button + status icons. |
| UI – Leads | `lib/pages/leads_page.dart` | Aggregated, filterable list of all found leads. |
| UI – Settings | `lib/pages/settings_page.dart` | Edit buyer industries and search seed queries. |
| UI – Run | `lib/pages/site_run_page.dart` | Live trace + lead cards for a single run; persists results. |
| Theme | `lib/theme.dart` | StanHandel-inspired red/steel Material 3 theme. |
| Persistence | `lib/services/object_box.dart`, `lib/models/entities.dart` | ObjectBox store, entities and seeding of defaults. |
| Agent | `lib/services/scraper_agent.dart` | Best-first crawl + lead extraction (HTML-cleaned). |
| Scraping | [`flutter_scrapper`](https://pub.dev/packages/flutter_scrapper) | On-device page fetching & content extraction. |
| Local AI | `lib/services/relevance_model.dart` | Lead affinity, product detection, configurable buyer-industry detection & seed queries. |
| Generative UI | `lib/services/genui_prompter.dart` | Turns the agent's pivot options into a [genui](https://pub.dev/packages/genui) surface. |
| Models | `lib/models/agent_models.dart` | Steps, leads, decisions, and the final report. |

### Generative UI for input & pivots (genui)
The agent doesn't just dump results — when **user input would help** or there's a
**possible pivot**, it asks, using the [genui](https://pub.dev/packages/genui)
A2UI framework to *generate* the UI on the fly:

- **Ambiguous goal** (empty query): after scanning the page, the agent generates
  a UI asking *"What should I look for on {host}?"* with concrete options
  (emails, prices, links, images) plus suggestions drawn from the page's own
  headings.
- **Nothing found**: the agent generates a *pivot* UI — *"I couldn't find
  '{query}'. Where should I look next?"* — offering its most promising unopened
  links (e.g. a *Contact* or *Pricing* page) and a *Broaden the search* option.
- **Results found, but relevant branches unexplored**: it offers to *dig deeper*
  into specific sections it hasn't opened yet.

Under the hood, `GenUiPrompter` builds A2UI messages (`createSurface` +
`updateComponents`) describing a `Column` of `Text` + `Button` components, feeds
them to a genui `SurfaceController` (with the basic catalog), and renders them
with genui's `Surface` widget. Tapping an option pivots the agent: it re-runs
with a new query, a new start URL, or a broader page budget.


### Goal detection
The second input sets the agent's goal and tunes navigation:

- `contact email` / `email` → collects emails, and **prefers Contact/About pages**.
- `phone` → collects phone numbers, prefers Contact/Support pages.
- `prices` / `cost` → collects prices, prefers Pricing/Shop/Product pages.
- `images` / `photo` → collects image URLs, prefers Gallery/Media pages.
- `links` → collects on-site links.
- anything else → ranks readable text snippets by relevance to your query.

### The on-device model — Gemma 3 Nano E2B, tuned for metal sales leads
The app is aimed at **finding sales leads / offers for a metal (steel) trading
business** (the kind of range sold by [stanhandel.pl](https://stanhandel.pl):
blachy, rury, pręty, profile, kątowniki, płaskowniki, ceowniki, dwuteowniki,
siatki, stal nierdzewna / ocynkowana, aluminium, miedź, mosiądz, plus services
like cięcie and gięcie).

**Model choice.** Comparing the on-device options in
[`flutter_gemma`](https://pub.dev/packages/flutter_gemma#model-capabilities)
against this use case (Polish + English content, structured lead extraction,
phone-friendly), **Gemma 3 Nano E2B (`gemma-3n-E2B-it`)** is the best fit:

| Model | Multilingual (PL) | Multimodal | Function calling | Phone-friendly |
| --- | --- | --- | --- | --- |
| **Gemma 3 Nano E2B** (`gemma-3n-E2B-it`) | ✅ 140+ langs | ✅ text+image | ✅ | ✅ ~2B effective |
| Gemma 3 Nano E4B (`gemma-3n-E4B-it`) | ✅ | ✅ | ✅ | ⚠️ heavier (~4B) |
| Gemma3 1B (`gemma3-1b-it`) | ⚠️ limited | ❌ text only | ✅ | ✅ |
| Hammer 2.1 / Qwen2.5 0.5–1.5B | ⚠️ weaker PL | ❌ | ✅ | ✅ |
| DeepSeek R1 Distill 1.5B | ⚠️ | ❌ | ❌ | ✅ |

- **Polish + English** — 140+ language coverage handles Polish stanhandel.pl
  content far better than a text-only 1B or an embedding-only stand-in.
- **Function calling** — lets the agent emit *structured* leads (products,
  prices, quantities, contacts, industries) rather than just a score.
- **Multimodal** — can later read product photos / scanned price tables.
- **Phone-friendly** — ~2B effective parameters (MatFormer + per-layer
  embeddings) keep it on-device, unlike the heavier E4B.

`RelevanceModel` is the **on-device stand-in** for that model. It runs entirely
locally and matches by **meaning, not exact phrase**, bilingually
(Polish + English):

- **Polish diacritics are folded** (ł→l, ą→a, ś→s …) so "miedź" matches "miedzi"
  and users can type without accents;
- words are **stemmed and prefix-matched**, handling Polish inflection
  ("blacha" / "blachy" / "blach", "rura" / "rury" / "rur");
- the query is **expanded with metal-domain synonyms** across both languages —
  "blacha" ↔ sheet/plate, "rura" ↔ pipe/tube, "pręt" ↔ bar/rod, "nierdzewna" ↔
  stainless/inox, "cennik" ↔ offer/price, "hurt" ↔ wholesale, "dostawca" ↔
  supplier;
- snippets that read like a real **offer/lead** (mention products, pricing,
  wholesale, supplier, stock…) get a small affinity boost so they outrank page
  chrome.

It's a tiny, phone-friendly stand-in for **Gemma 3 Nano E2B** (`gemma-3n-E2B-it`),
and drives both content ranking and link navigation.

## Packages used
- [`flutter_scrapper`](https://pub.dev/packages/flutter_scrapper) – on-device HTML scraping (Android/iOS only).
- [`genui`](https://pub.dev/packages/genui) – generative UI (A2UI) the agent uses to ask for input / offer pivots.
- `html` – parses anchors so the agent can navigate between pages.
- `http` – networking support.

> Note on [`flutter_gen`](https://pub.dev/packages/flutter_gen): it is an asset/font
> **code generator** and only adds value once the project ships bundled assets
> (images, fonts). This app currently has no custom assets, so `flutter_gen`
> would generate nothing useful and was intentionally left out to keep the build
> clean. Add assets to `pubspec.yaml` and run `dart run build_runner build`
> if/when you introduce them.

## Running

The app runs on **Android, iOS, macOS and Windows**. On mobile the agent uses
the on-device `flutter_scrapper`; on desktop it uses the `http` fetcher
(`flutter_scrapper` throws `UnsupportedPlatformException` off-mobile, so the
`PageFetcher` abstraction swaps in `HttpPageFetcher` there).

```bash
flutter pub get
flutter run             # pick an Android / iOS / macOS / Windows target
```

### Try it
- Website: `stanhandel.pl`, Query: `blacha ocynkowana` (matches sheet/plate offers)
- Website: a steel supplier site, Query: `rury profile` (watch it follow the offer/asortyment links)
- Website: any company site, Query: `kontakt sprzedaż` or `hurt dostawca`

## Tests

```bash
flutter test
```
