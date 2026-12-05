#!/usr/bin/env bash

# workspace-name: Jekyll (static site generator)

# Installed by the Jekyll plugin (plugins.sh --install jekyll); __WORKSPACE__ is the workspace it was installed into.
#
# Make a static site with Jekyll on the official Ruby image (Jekyll 4.4.1, the latest, or 4.3.4 with --line; both on
# Ruby 3.4.13): the demo site (made-up notes, a pager, a draft, a future post, an unpublished post, a feed and a
# sitemap), or a bare `jekyll new` site with --plain. Its first start makes the site and builds it for the project's
# address. The workspace is container-based (DDEV by default, at https://<name>.ddev.site, where DDEV's nginx serves the
# built site); --runtime docker, podman or kubernetes builds it on Docker Compose, Podman or a Kubernetes cluster
# instead. An edit shows once the site is built again: cmd-jekyll-rebuild.sh, or cmd-jekyll-watch.sh in a screen.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

# Distribution.
distribution_name="jekyll";
distribution_title="Jekyll";
distribution_webroot="site/_site";

ARGPARSE_DESCRIPTION="Build a ${distribution_title} project in __WORKSPACE__"
# The args file comes with the plugin: core/scripts/plugins/jekyll/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/jekyll/args/arg-jekyll.sh || exit 1 ;

shift $#;

jekyll_build ;
