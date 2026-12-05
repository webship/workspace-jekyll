#!/usr/bin/env bash
# Build the Jekyll site for its own address (_config.yml, then .webship-jekyll/_config.workspace.yml: its url), from the
# project's folder in its container. Gems the site's Gemfile adds are installed into the project first
# (.webship-jekyll/gems). Placed by the Jekyll builder of the workspace.
#   jekyll-build.sh            build it once
#   jekyll-build.sh --watch    keep building it as its files change; a watch already running is ended first
#   jekyll-build.sh --stop     end the watch that runs (a screen closed without Ctrl-C leaves it running)
set -e
cd /var/www/html
set -a ; . ./.webship-jekyll/env.sh ; set +a
pidfile=/var/www/html/.webship-jekyll/watch.pid
# The watch that runs, if any: its pid, when that process is still a jekyll build.
running() { local pid ; pid="$(cat "${pidfile}" 2> /dev/null)" || return 1 ; [ -n "${pid}" ] && tr '\0' ' ' < "/proc/${pid}/cmdline" 2> /dev/null | grep -q 'jekyll build' && echo "${pid}" ; }
if [ "${1:-}" = --stop ] || [ "${1:-}" = --watch ] ; then
  if pid="$(running)" ; then kill "${pid}" ; echo "The watch that ran (${pid}) is ended." ; fi
  rm -f "${pidfile}"
  [ "${1}" = --stop ] && exit 0
fi
mkdir -p "${GEM_HOME}" "${BUNDLE_APP_CONFIG}" "${HOME}"
cd site
# The image's gems first, with nothing fetched; rubygems.org only for a gem the site adds.
bundle check > /dev/null 2>&1 || bundle install --local --quiet 2> /dev/null || bundle install --prefer-local --quiet
[ "${1:-}" = --watch ] && echo $$ > "${pidfile}"
exec bundle exec jekyll build --config "_config.yml,../.webship-jekyll/_config.workspace.yml" "$@"
