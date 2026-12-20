# Daily Notes App — Feature Roadmap

## Project location

- **Root:** [`~/projects/daily`](/Users/vragunathan/projects/daily) (create if missing; folder does not exist yet)
- **Features doc:** copy this plan’s feature content to [`~/projects/daily/FEATURES.md`](/Users/vragunathan/projects/daily/FEATURES.md) as the project’s living feature list
- **App:** SwiftUI macOS app living in that folder (Xcode project or `Package.swift` + app target)

## App identity

- **Display name:** Daily
- **Bundle ID:** `com.hkt.daily`

## Your core (keep as foundations)

- **Daily note per day** — auto-created for “today,” calendar/day navigation for past days
- **Standalone notes** — separate library from the daily stream
- **Markdown editing** — write in Markdown with live or split preview
- **Per-role fonts** — system font pickers for body text vs code blocks
- **Motion-forward UI** — subtle transitions for day changes, note open/close, sidebar, focus mode

**Default stack assumption:** SwiftUI + AppKit bridges where needed (font panel, text kit), local-first storage (SQLite or SwiftData), optional iCloud later.

---

## Suggested features (high value)

### Daily workflow

- **Morning template** — optional starter structure (Priorities / Notes / Wins) applied only when a day’s note is first created
- **Inline tasks in daily notes** — `- [ ]` checkboxes that roll incomplete items into tomorrow (or a “Carry over” action)
- **Calendar / timeline sidebar** — jump by date; dots or badges for days with content or open tasks
- **Quick Capture** — global hotkey (e.g. ⌘⇧N) to append to today’s note from anywhere without opening the full window
- **End-of-day review** — light prompt or section to mark wins / what to carry forward

### Standalone notes

- **Folders or tags** (pick one primary organizer for MVP) — tags scale better for a notes app; folders feel familiar
- **Pin / favorite** — keep a few notes always at the top
- **Linking** — `[[wikilinks]]` between standalone notes and daily notes (turns the vault into a lightweight PKM without Notion complexity)
- **Backlinks panel** — show which days/notes reference the current note

### Editing & Markdown

- **WYSIWYG Markdown** (or clean split view) — hide raw syntax when not focused; keep code fences obvious
- **Slash commands** — `/task`, `/heading`, `/code`, `/date` for speed
- **Syntax highlighting** in fenced code blocks (language tag aware)
- **Typewriter / focus mode** — dim chrome, center the caret line; pairs well with your animation goals
- **Export** — Markdown file, PDF, and “Copy as rich text” for Mail/Slack

### Look & feel (Mac-native polish)

- **Appearance** — system / light / dark; optional accent color
- **Density modes** — comfortable vs compact line height and sidebar width
- **Window modes** — standard + compact floating “today” panel + full-screen writing mode
- **Haptics-free but tactile motion** — springy day swipe, staggered list appearance, gentle checkbox settle (prefer `SwiftUI` springs over flashy effects)
- **Menu bar extra** — today’s title + open tasks count; click to open Quick Capture

### Search & organization

- **Omnibar search** (⌘K) — fuzzy find across daily + standalone notes, jump to date, create note
- **Full-text search** with highlighted snippets
- **Smart filters** — “notes with open tasks”, “edited this week”, “untagged”

### System integration (what makes it feel native)

- **Spotlight / Continuity-friendly** — index note titles (and optionally bodies) for system search
- **Widgets** — small “Today” widget (title + next 3 open tasks)
- **Share extension** — send selected text/URL into today’s note or a new standalone note
- **Services / Shortcuts** — “Append to Today”, “New Standalone Note”
- **Lock screen / privacy** — optional Face ID / Touch ID to reveal note contents (useful if notes are personal)

### Data & trust

- **Local-first** with automatic local backups / Time Machine–friendly file layout
- **iCloud sync** (phase 2) — same Apple ID across Macs; conflict UI kept simple (last-writer or manual pick)
- **Version history per note** — snap on idle or on day boundary for daily notes
- **Import** — plain Markdown folder / Day One / Apple Notes export where practical

### Nice-to-haves (later)

- Daily streak / writing minutes (optional, non-gamified)
- Attachments (images, PDFs) with drag-drop
- Tables and callouts in Markdown
- Multiple daily journals (Work / Personal) if one stream feels cramped
- AI assist as opt-in only (summarize day, extract tasks) — never required for core UX

---

## Recommended MVP (build first)

Ship a delightful single-window Mac app with:

1. Auto daily note + calendar day picker  
2. Standalone notes list (tags + pin)  
3. Markdown editor with live preview or WYSIWYG-lite  
4. Separate body/code font pickers from installed fonts  
5. Inline `- [ ]` tasks + carry-over to next day  
6. ⌘K search + Quick Capture hotkey  
7. Light/dark, focus mode, and a few intentional animations  
8. Local SwiftData/SQLite storage + Markdown export  

Defer to v1.1+: wikilinks/backlinks, menu bar app, widgets, Share/Shortcuts, iCloud, version history.

```mermaid
flowchart LR
  subgraph surfaces [Surfaces]
    Today[DailyNote]
    Lib[StandaloneNotes]
    Capture[QuickCapture]
    Search[Omnibar]
  end
  subgraph core [Core]
    Editor[MarkdownEditor]
    Tasks[TaskCarryOver]
    Fonts[FontSettings]
    Store[LocalStore]
  end
  Today --> Editor
  Lib --> Editor
  Capture --> Today
  Search --> Today
  Search --> Lib
  Editor --> Tasks
  Editor --> Fonts
  Today --> Store
  Lib --> Store
```

---

## Product principles (to guide “fancy UI”)

- **One primary surface for “today”** — calendar and library are secondary, not a dashboard of cards
- **Motion = orientation** — animate day changes and focus entry/exit; avoid constant decorative motion
- **Typography is the brand** — font choices and spacing matter more than chrome
- **Keyboard-first** — every common action has a shortcut; mouse is optional for power use
