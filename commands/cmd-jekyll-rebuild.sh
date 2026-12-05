#!/usr/bin/env bash

# workspace-name: Jekyll: build the site again

# Installed by the Jekyll plugin (plugins.sh --install jekyll); __WORKSPACE__ is the workspace it was installed into.
#
# Build the site of a Jekyll project again, in its container, for its own address: a static site shows an edit once it
# is built again. On every runtime (DDEV, Docker Compose, Podman, Kubernetes), through the runtime's own exec.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

ARGPARSE_DESCRIPTION="Build the site of a Jekyll project in __WORKSPACE__ again"
# The args file comes with the plugin: core/scripts/plugins/jekyll/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/jekyll/args/arg-jekyll-rebuild.sh || exit 1 ;

shift $#;

jekyll_rebuild ;
