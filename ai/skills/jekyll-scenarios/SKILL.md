---
name: jekyll-scenarios
description: The phrases of the step pack for Jekyll sites (@webship-js/jekyll-steps) for webship-js scenarios of a static site built with Jekyll in the container-based Webship Workspace (DDEV by default) with cmd-jekyll-project.sh — the listing and its pager, a post and its date, what the site publishes and leaves out (drafts, future and unpublished posts), its feed and sitemap and the address they carry, its canonical address and structured data, a capped crawl of its internal links, outside requests and its not-found page. Use when writing or fixing a feature for such a project, or when a step about the static site does not match.
---

# Scenarios for a Jekyll site

A reader opens the site's home page, pages through its posts, opens one, follows its feed. The writer wants only what
is meant to be published on the site, at the site's own address. The pack's phrases say "the static site", never the
platform's name. The workspace is container-based (DDEV by default). The pack's own features are its examples:
`examples/listing.feature` (the listing, the pager, a post), `examples/publishing.feature` (published posts, a
draft, a future post, an unpublished post), `examples/feeds.feature` (the feed, the sitemap, the canonical address,
structured data) and `examples/health.feature` (the crawl, outside requests, the not-found page).

## The book

For any automated functional testing in this work (a Gherkin feature, a step definition, choosing a
step, a test run and its failures), read the book *Automated Functional Testing Recipes* first.

- **Where.** Use the first that exists: `.claude/automated-functional-testing-recipes/` in the project,
  `~/.claude/automated-functional-testing-recipes/` (installed by webship/webship-js-ai-agent,
  webship/webship-js-skills or webship/ai-agents), or
  https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes
- **How.** Its `README.md` first, then the chapter that matches the task (one file per chapter,
  named by its subject), not the single complete file.
- **Which wins.** The installed webship-js package and the step pack are the source of truth for
  step phrasing. When they differ from the book, follow them and say so.
- **For Jekyll.** Start with `ch05-navigation-recipes.md` (pages, links, the pager), `ch09-table-list-testing.md` (a
  listing and its order), `ch41-xml-yaml-testing.md` (the feed and the sitemap) and `ch26-testing-cms-applications.md`
  (what a site built from content publishes).

## Keeping a suite green

- The demo site of the builder has five made-up posts of 2026 ("The first frost", "Curlews return", "A spring tide",
  "The swifts leave", "The first gale"), three to a page; a draft ("A draft about the heron"), a post dated 2099 ("A
  note from the future") and a post with `published: false` ("A note kept back"); an about page; a feed and a sitemap.
  A `--plain` site has minima's one welcome post, a feed, and no sitemap or pager.
- The pack only reads the site; a run changes nothing. An edit to the site's source shows only once it is built again:
  `bash cmd-jekyll-rebuild.sh <project>` before the run.
- The listing and pager steps read minima's markup (`.post-list a.post-link`, a pager with `rel="next"` and
  `rel="prev"` links); a site of another theme sets `worldParameters.staticSite.selectors`.
- A page's description is webship-js's own step: `Then the meta tag should exist with the following attributes:`.

## The phrases

16 step definitions; each has five examples in its JSDoc block.

### `jekyll-listing.steps.js` (6)

- `Then the static site should list the posts "<A>", "<B>" and "<C>" in this order` (or `the post "<A>"`)
- `When I follow the static site's pager to older posts` / `newer posts`
- `Then the static site's pager should say page <n> of <m>`
- `Then the static site should list <n> posts in all`
- `When I open the static site post "<title>"`
- `Then the static site post should be dated "<YYYY-MM-DD>"`

### `jekyll-publishing.steps.js` (2)

- `Then the static site should not publish the post "<title>"` / `the draft` / `the future post` (optionally `at "<path>"`)
- `Then the static site should publish the post "<title>" at "<path>"`

### `jekyll-feeds.steps.js` (5)

- `Then the static site's feed should list the posts "<A>" and "<B>" in this order`
- `Then the static site's sitemap should list the address "<path>"` / `should not list`
- `Then the static site's feed and sitemap should use the site's own address`
- `Then the static site page should have its own canonical address`
- `Then the static site post should carry structured data of type "<type>"` (or `page`: BlogPosting, WebSite, WebPage)

### `jekyll-health.steps.js` (3)

- `Then every internal link of the static site should answer 200, skipping off-site and fragment-only links`
- `Then the static site should make no outside requests`
- `Then a missing static site address should answer 404 with the page "<text>"`
