Write webship-js scenarios for a Jekyll site that already exists in the Webship Workspace.

The launch command below is for Claude Code, the default; the text between the triple quotes can be given to another AI CLI as it is.

```
claude --permission-mode bypassPermissions """
Write webship-js scenarios for the Jekyll site <name> in this sites folder
# ~/workspace/<dev|test|sandboxes|demos> · https://<name>.ddev.site · container-based (DDEV by default)
# the step pack for Jekyll sites only reads the site: a run changes nothing
# a feature to write or a run to read: the book Automated Functional Testing Recipes first (its README.md, then the matching chapter), from .claude/automated-functional-testing-recipes/ in the project, ~/.claude/automated-functional-testing-recipes/ or https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes

1. Read site/_config.yml, site/_posts/ and site/_drafts/: which posts are published, which are drafts, dated in the future or published: false, and which plugins the site uses (feed, sitemap, pagination, SEO)
2. When the project has no cucumber.js, run bash cmd-tools-testing.sh <name>
3. Write tests/features/publishing.feature (each published post at its address, in the listing and the feed; each draft, future and unpublished post nowhere) and tests/features/site.feature (the pager, the feed and sitemap and the site's address, a crawl of the internal links, the not-found page), with the skill jekyll-scenarios
4. bash cmd-jekyll-rebuild.sh <name>, then bash cmd-tools-testing.sh <name> --run, until every scenario passes for a reason you can say

Report the scenarios, what ran, and what passed.
"""
```
