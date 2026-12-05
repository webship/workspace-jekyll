Build a static site with Jekyll in a sites folder, serve it, and prove it with webship-js.

The launch command below is for Claude Code, the default; the text between the triple quotes can be given to another AI CLI as it is.

```
claude --permission-mode bypassPermissions """
Build the Jekyll site named <name> in this sites folder, serve it and test it with webship-js
# ~/workspace/<dev|test|sandboxes|demos> · https://<name>.ddev.site · container-based (DDEV by default)
# the builder deletes a project of the same name first: stop if <name> is a project somebody still needs
# nothing on the host: Ruby, Bundler and Jekyll run in the project's container
# a feature to write or a run to read: the book Automated Functional Testing Recipes first (its README.md, then the matching chapter), from .claude/automated-functional-testing-recipes/ in the project, ~/.claude/automated-functional-testing-recipes/ or https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes

1. bash cmd-jekyll-project.sh <name> --install   (the demo site, made and built at its first start: some minutes)
2. bash cmd-tools-testing.sh <name>   (webship-js, the step pack for Jekyll sites, the site's address, a first feature)
3. bash cmd-tools-testing.sh <name> --run, and read every failure from its message and hint
4. Add a post of your own to site/_posts/, build the site again (bash cmd-jekyll-rebuild.sh <name>), and add a scenario that finds it in the listing and the feed, from the skill jekyll-scenarios

Report the address, what ran, what passed, and what you changed.
"""
```
