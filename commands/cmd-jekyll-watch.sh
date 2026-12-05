#!/usr/bin/env bash

# workspace-name: Jekyll: build the site on every change

# Installed by the Jekyll plugin (plugins.sh --install jekyll); __WORKSPACE__ is the workspace it was installed into.
#
# Keep building the site of a Jekyll project as its files change (jekyll build --watch), in its container, until it is
# stopped (Ctrl-C): run it in a screen. A new watch ends the one that runs; --stop ends it and starts none. On every
# runtime, through the runtime's own exec.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

ARGPARSE_DESCRIPTION="Keep building the site of a Jekyll project in __WORKSPACE__ as its files change"
# The args file comes with the plugin: core/scripts/plugins/jekyll/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/jekyll/args/arg-jekyll-watch.sh || exit 1 ;

shift $#;

jekyll_watch ;
