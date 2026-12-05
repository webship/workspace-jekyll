/**
 * Jekyll for Webship Workspace: a plugin for static sites built with Jekyll.
 *
 * What the package carries is placed by the installer from the manifest: the builder and the two build commands in the
 * sites folders, its functions, argparse and machine files (the site's start and build scripts, the script that makes
 * the demo site, a first feature) under core/scripts/plugins/jekyll/, and its AI items (ai/) in the AI folders. The
 * builder makes a Jekyll site at its first start on the official Ruby image by digest, its gems compiled into the image;
 * a static site has no database, so its backup is its folder. The step pack (@webship-js/jekyll-steps) goes into the
 * testing setup of such a project with the core's `cmd-tools-testing.sh <project>`. What register() adds is what the
 * assistant is told.
 *
 * Everything the dashboard is asked for goes through `api`; this package requires nothing from the dashboard's own
 * files, so it can be installed from npm and removed without a trace.
 */

import type { PluginApi } from '@webship.co/workspace-plugin-api';

/** The plugin's name, which its functions are named after. */
export const PLATFORM = 'jekyll';

/** The commands the installer places in every sites folder. */
export const COMMANDS = ['cmd-jekyll-project.sh', 'cmd-jekyll-rebuild.sh', 'cmd-jekyll-watch.sh'];

/** The agents the installer places in the AI Agents folder. */
export const AGENTS = ['jekyll-builder', 'jekyll-tester'];

/** The skill the installer places in the AI Skills folder (a folder each, with its SKILL.md). */
export const SKILLS = ['jekyll-scenarios'];

/** The slash command the installer places in the AI Commands folder. */
export const AI_COMMANDS = ['jekyll-test'];

/** The prompts the installer places in the AI Prompts folder: whole launch commands for a new session. */
export const PROMPTS = ['jekyll-build-and-test', 'jekyll-scenarios-for-a-project'];

/** What the assistant is told about Jekyll in this workspace. */
export function assistantContext(): string {
  return [
    'Jekyll (a plugin, @webship.co/workspace-jekyll): its builder makes a static site with Jekyll on the official Ruby image by digest, with',
    '`bash cmd-jekyll-project.sh <name> --install` from a sites folder (dev, test, sandboxes, demos), at https://<name>.ddev.site: Jekyll 4.4.1',
    'by default, or `--line 4.3.4`, both on Ruby 3.4.13; the demo site (made-up notes, a pager, a draft, a future post and an unpublished post',
    'that must stay off the site, a feed, a sitemap) or `--plain`, a bare `jekyll new` site. The site\'s gems are compiled into the image (no',
    'compilers kept); its first start makes the site in <project>/site/ and builds it for the project\'s address into site/_site, which DDEV\'s',
    'nginx serves on DDEV and jekyll serve elsewhere. A static site shows an edit only once it is built again:',
    '`bash cmd-jekyll-rebuild.sh <name>`, or `bash cmd-jekyll-watch.sh <name>` in a screen (jekyll build --watch, until stopped).',
    'It has no database and no users: the row\'s Backup archives its folder. `--runtime docker`, `podman` or `kubernetes` builds it there instead.',
    '`bash cmd-tools-testing.sh <name>` sets up webship-js with the step pack @webship-js/jekyll-steps: its steps check the listing and its pager,',
    'that drafts, future and unpublished posts are nowhere, the feed and the sitemap and the address they carry, the canonical address and',
    'structured data, a capped crawl of the internal links, outside requests and the not-found page; it needs only the site\'s address.',
    `For building or fixing a Jekyll project, hand over to the agent \`${AGENTS[0]}\`; for testing one, to \`${AGENTS[1]}\`.`,
    `The plugin also places the skill ${SKILLS.map((a) => `\`${a}\``).join(', ')} (the step pack's phrases) in ai-skills/,`,
    `the command ${AI_COMMANDS.map((a) => `\`/${a} <project>\``).join(', ')} in ai-commands/ and the prompts ${PROMPTS.map((a) => `\`${a}\``).join(' and ')} in ai-prompts/.`,
  ].join(' ');
}

export function register(api: PluginApi): void {
  api.addAssistantContext(assistantContext);
}
