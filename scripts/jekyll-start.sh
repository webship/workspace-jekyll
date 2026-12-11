#!/usr/bin/env bash
# The Jekyll site's start in its container, from the project's folder (/var/www/html), as the project's own user: its
# settings (.webship-jekyll/env.sh); the site made once (jekyll-demo-site.sh, or a bare `jekyll new` for a plain site);
# the site built for its own address; then, off DDEV (`serve`), the built site served by jekyll serve as the main
# process, so a stop reaches it; on DDEV, where nginx serves it, the daemon stays, so DDEV does not start it again.
# Placed by the Jekyll builder of the workspace.
set -e
cd /var/www/html
set -a ; . ./.webship-jekyll/env.sh ; set +a
mkdir -p "${GEM_HOME}" "${BUNDLE_APP_CONFIG}" "${HOME}"
# Made in a folder of its own and moved into place only once whole: a make cut short leaves no half site for the next
# start to trust; the next start makes it again from nothing.
if [ ! -f site/_config.yml ] ; then
  rm -rf site.new
  mkdir site.new
  if [ "${JEKYLL_SITE_KIND}" = plain ] ; then
    ( cd site.new && jekyll "_${JEKYLL_LINE}_" new site --skip-bundle > /dev/null \
      && printf '\n# Added by the Jekyll builder of the workspace: no longer bundled with Ruby 3.4, needed by Jekyll 4.3 and Liquid 4.\ngem "csv"\ngem "base64"\ngem "bigdecimal"\n' >> site/Gemfile \
      && cd site && { bundle install --local --quiet 2> /dev/null || bundle install --prefer-local --quiet ; } )
  else
    ( cd site.new && bash ../.webship-jekyll/jekyll-demo-site.sh "${JEKYLL_LINE}" site )
  fi
  rm -rf site && mv site.new/site site && rmdir site.new
fi
bash ./.webship-jekyll/jekyll-build.sh
if [ "${1:-}" = serve ] ; then
  cd site
  exec bundle exec jekyll serve --host 0.0.0.0 --port 4000 --no-watch --skip-initial-build --config "_config.yml,../.webship-jekyll/_config.workspace.yml"
fi
exec sleep infinity
