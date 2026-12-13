# Air catalog: design direction

**Job:** Help players find and install a Minecraft version or resource on an iPhone without the interface getting in the way. Preserve the existing Air identity, filters, wallpaper support, and compact resource list. This pass is deliberately confined to status presentation, not networking or game compatibility.

## Pass 1 — design plan

- **Color intent (dark appearance reference):** Graphite `#1C1C1E` surface, Mist `#F2F2F7` primary text, Slate `#AEAEB2` secondary text, Air Blue `#0A84FF` actions, Neutral Fill `#39393D` control surface. Use UIKit semantic colors in implementation instead of fixed swatches: preserve light appearance, increased contrast, and existing wallpaper choices.
- **Type:** The existing system family, with Dynamic Type body for status/detail, headline for an actionable footer title or retry. No separate display typeface; a utility screen should remain familiar and legible.
- **Layout:** Keep the resource browser, search and filters intact. The one focal element when a request fails is the retry control, situated within the actual results pane (not across the filter sidebar). Keep status/action text left-aligned in a bounded-width group. Results that already loaded stay visible; the retry becomes a footer rather than a new banner or modal.

```
+----- tabs / search --------------------------------+
| filters | results                                 |
| source  |  Loading...                             |  loading (spinner)
| version |                                         |
+---------+-----------------------------------------+

+----- tabs / search --------------------------------+
| filters |                                         |
| source  |  [specific failure message]              |
| version |  [ Retry ]                               |  error
+---------+-----------------------------------------+

+----- tabs / search --------------------------------+
| filters | resource item                            |
| source  | resource item                            |
| version | Retry / [reason, one-line detail]        |  page error
+---------+-----------------------------------------+
```

- **Principles:** one state at a time; an error never impersonates an empty list; no inactive-tab state leaks; no duplicate error message; no unnecessary animation; actual actions use buttons/cells rather than invisible gesture targets.

## Pass 2 — critique before implementation

A branded hero or new card kit would look attractive in a mockup, but would waste vertical space on the iPhone's short landscape catalog, clash with custom backgrounds, and move the player's focus away from the game. Replace that idea with a compact inline state group using native semantic typography and a clearly discoverable retry. Preserve the existing 54-point resource rows; only the pagination footer gains explicit state and reason. Existing translation keys cover the new UI, so no English-only strings are introduced.

## Review after implementation

Verify on an iPhone in landscape and portrait (including narrow split view), dark/light mode, large text, VoiceOver and Reduce Motion. Simulate first-page errors, existing-result pagination failures, filter-empty results, a slow connection, rapid tab switching, and retry. Check that search and filter controls remain usable. The source-level tests are not a substitute for UIKit rendering or native device testing.
