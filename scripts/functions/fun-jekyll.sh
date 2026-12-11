#!/usr/bin/env bash

# Jekyll for the Webship Workspace: build a static site with Jekyll on the official Ruby image, serve the site it
# builds, rebuild it on request, and wire the step pack for Jekyll sites into the testing setup of such a project.
#
# Placed by `plugins.sh --install jekyll` in core/scripts/plugins/jekyll/functions/, where bootstrap sources it after the
# core's own functions. Everything runs in containers.
#
# The image: Ruby 3.4.13 from the official image by its digest, and the site's gems (Jekyll of the line, the theme and
# the plugins the site uses) installed into it at its build, in /opt/webship-jekyll/gems. Their C extensions
# (eventmachine, http_parser.rb, bigdecimal) are compiled in the same RUN that installs the build tools and then purges
# them, so the image the site runs in has no compilers. A gem a person adds to the site's Gemfile is installed into the
# project (.webship-jekyll/gems) at the next build; one with a C extension needs the build tools again (README).
#
# The site is made at the project's first start, in the container, by jekyll-demo-site.sh (nothing of it ships with the
# plugin; --plain makes a bare `jekyll new` site instead), and built for the project's own address (its url, in
# .webship-jekyll/_config.workspace.yml, given to every build after _config.yml). Then:
#   on DDEV        DDEV's own nginx serves site/_site (the project's docroot; the plugin's own nginx config, which answers
#                  an address the site does not have with its 404.html); Ruby is in DDEV's web container, and a daemon
#                  makes and builds the site at each start;
#   elsewhere      the runtime layer's generic stack on the official Ruby image by digest, its start building the site
#                  and serving site/_site with jekyll serve (no watching, no build of its own).
# A static site is built, not run: an edit shows once the site is built again, with cmd-jekyll-rebuild.sh <project>, or
# all the time in a screen with cmd-jekyll-watch.sh <project> (jekyll build --watch).
#
# The project's folder: site/ (the site's source; site/_site, what is served), .webship-jekyll/ (0700): env.sh (the
# settings of the builds), line, kind, _config.workspace.yml, the scripts, gems/ (gems the site adds).
#
# A project of this builder is recognised by its mark (.ddev/config.jekyll.yaml on DDEV, `platform: jekyll` in
# compose.yaml elsewhere). It has no database (DDEV's db is omitted): its backup is its folder. These names are the
# ones the core's tools look for:
#   set_jekyll_users          none: a static site has no users
#   add_jekyll_users          says so                                               (cmd-tools-add-users.sh <project> jekyll)
#   cancel_jekyll_users       says so
#   testing_configure_jekyll  the step pack in the testing stack                    (cmd-tools-testing.sh <project>)
#   jekyll_is_project

readonly JEKYLL_STEPS_PACKAGE='@webship-js/jekyll-steps';
readonly JEKYLL_STEPS_VERSION='^2.0.0';

# The lines the builder is proven with, and the Ruby they run on: the official image, by digest (Debian 12, as DDEV's
# web image is).
readonly JEKYLL_LINES='4.4.1 4.3.4';
readonly JEKYLL_DEFAULT_LINE='4.4.1';
readonly JEKYLL_RUBY_IMAGE='docker.io/library/ruby@sha256:b9ca1b2b1f19a50b4f496c5c3af813151dd03a19ee053c157c4ee569c1e581bb';   # 3.4.13-slim-bookworm
readonly JEKYLL_RUBY_VERSION='3.4.13';
# The gems of the site, installed into the image with Jekyll of the line: the theme and the plugins the site uses, and
# csv and base64, which Ruby 3.4 no longer ships and Jekyll 4.3 needs, and bigdecimal, which Ruby 3.4 no longer ships and
# Liquid 4 needs on both lines (google-protobuf brought it in until 4.37.0, #7). The versions the pack's demo is proven with.
readonly JEKYLL_SITE_GEMS='minima:2.5.2 jekyll-feed:0.18.0 jekyll-seo-tag:2.9.1 jekyll-sitemap:1.4.0 jekyll-paginate:1.1.0 csv:3.3.7 base64:0.3.0 bigdecimal:4.1.3';
readonly JEKYLL_IMAGE_GEMS='/opt/webship-jekyll/gems';
# The libraries Ruby itself needs at run time, which the official image has and DDEV's web image does not all have.
readonly JEKYLL_RUBY_LIBS='libyaml-0-2 libffi8 libgmp10';

readonly JEKYLL_PORT='4000';
readonly JEKYLL_OWN='.webship-jekyll';
readonly JEKYLL_SITE='site';
readonly JEKYLL_RUNTIMES='ddev docker podman kubernetes';
# The site's container is capped at this on every runtime, through the core's runtime layer (rt_memory, core 1.0.60):
# DDEV's web container on DDEV (nginx, PHP-FPM unused, and the builds), the stack's web container elsewhere (the builds
# and jekyll serve); a person's `memory:` in core/config/plugin.jekyll.settings.yml wins.
readonly JEKYLL_MEMORY='512m';
readonly JEKYLL_MAIL_MEMORY='128m';
readonly JEKYLL_IN_CONTAINER='/var/www/html';

# No users: a static site has none.
function set_jekyll_users() {
  users=();
}

function jekyll_runtime() {
  if declare -f runtime_of > /dev/null ; then runtime_of ; else echo 'ddev' ; fi
}

function jekyll_url() {
  if declare -f rt_url > /dev/null ; then rt_url ; else echo "https://${PROJECT_NAME}.ddev.site" ; fi
}

function jekyll_is_project() {
  local project_path="$1";
  [ -f "${project_path}/.ddev/config.jekyll.yaml" ] && return 0 ;
  declare -f rt_is_platform > /dev/null && rt_is_platform "${project_path}" jekyll ;
}

function jekyll_line_known() {
  case " ${JEKYLL_LINES} " in *" $1 "*) return 0 ;; *) return 1 ;; esac
}

function jekyll_plugin_dir() {
  echo "${WORKSPACE_SCRIPTS}/plugins/jekyll" ;
}

# The Dockerfile RUN that installs the site's gems into the image: the build tools first, the gems (their C extensions
# compiled), the build tools purged again, all in one layer, so the image keeps no compiler.
#   jekyll_gems_run <line> [ddev]
function jekyll_gems_run() {
  local line="$1" where="${2:-}" gems="jekyll:$1 ${JEKYLL_SITE_GEMS}" ;
  if [ "${where}" = ddev ] ; then
    # Debian's own archive only: DDEV's v1.24.7 web image also lists other archives, and PHP's (packages.sury.org)
    # answers "is not signed" there, which fails apt-get update. Those lists are set aside for this one RUN, and a trap
    # always puts them back, even when it fails; signatures are checked as ever.
    echo "RUN mkdir -p /tmp/webship-apt \\"
    echo "  && trap 'mv /tmp/webship-apt/* /etc/apt/sources.list.d/ 2> /dev/null ; rm -rf /tmp/webship-apt /var/lib/apt/lists/*' EXIT \\"
    echo "  && find /etc/apt/sources.list.d -type f ! -name debian.sources -exec mv {} /tmp/webship-apt/ ';' \\"
    # Ruby's own libraries too (the official image has them, DDEV's web image not all: psych needs libyaml), installed
    # by name, so the purge of the build tools keeps them.
    echo "  && apt-get update && apt-get install -y --no-install-recommends ${JEKYLL_RUBY_LIBS} build-essential \\"
  else
    echo "RUN apt-get update && apt-get install -y --no-install-recommends build-essential \\"
  fi
  echo "  && MAKEFLAGS=-j1 gem install --no-document --install-dir ${JEKYLL_IMAGE_GEMS} ${gems} \\"
  echo "  && apt-get purge -y --auto-remove build-essential && rm -rf /var/lib/apt/lists/* /root/.local/share/gem"
}

# The command the server's container runs off DDEV, from the project's root in it: the plugin's start script, which
# makes and builds the site, then serves it.
function jekyll_serve_line() {
  echo "exec bash ./${JEKYLL_OWN}/jekyll-start.sh serve" ;
}

# The settings of the builds, read by the start and build scripts: the line, the kind of site, its address, the gems
# (the image's, and the project's own for what the site adds), Ruby's home for the project's user.
#   jekyll_write_env <project folder> <line> <kind> <address>
function jekyll_write_env() {
  local project_path="$1" line="$2" kind="$3" address="$4" own ;
  own="${project_path}/${JEKYLL_OWN}" ;
  {
    echo "# The settings of the Jekyll site's builds, written by the Jekyll builder of the workspace; build again rather than"
    echo "# editing by hand."
    echo "JEKYLL_LINE=${line}"
    echo "JEKYLL_SITE_KIND=${kind}"
    echo "SITE_URL=${address}"
    echo "JEKYLL_ENV=production"
    echo "GEM_HOME=${JEKYLL_IN_CONTAINER}/${JEKYLL_OWN}/gems"
    echo "GEM_PATH=${JEKYLL_IN_CONTAINER}/${JEKYLL_OWN}/gems:${JEKYLL_IMAGE_GEMS}"
    # Bundler takes the gems already installed (the image's), and installs only what the site adds, into GEM_HOME.
    echo "BUNDLE_PATH__SYSTEM=true"
    echo "BUNDLE_APP_CONFIG=${JEKYLL_IN_CONTAINER}/${JEKYLL_OWN}/bundle"
    echo "HOME=${JEKYLL_IN_CONTAINER}/${JEKYLL_OWN}/home"
    echo "BUNDLE_JOBS=1"
    echo "MAKEFLAGS=-j1"
    echo "PATH=${JEKYLL_IN_CONTAINER}/${JEKYLL_OWN}/gems/bin:${JEKYLL_IMAGE_GEMS}/bin:/usr/local/bin:\${PATH}"
  } > "${own}/env.sh" ;
  printf 'url: "%s"\n' "${address}" > "${own}/_config.workspace.yml" ;
}

# The builder's own files: the line, the kind of site, the scripts.
function jekyll_write_own() {
  local project_path="$1" line="$2" kind="$3" own from ;
  own="${project_path}/${JEKYLL_OWN}" ; from="$(jekyll_plugin_dir)" ;
  mkdir -p -m 700 "${own}" && chmod 700 "${own}" || return 1 ;
  printf '%s\n' "${line}" > "${own}/line" && printf '%s\n' "${kind}" > "${own}/kind" || return 1 ;
  cp "${from}/jekyll-start.sh" "${from}/jekyll-build.sh" "${from}/jekyll-demo-site.sh" "${own}/" || return 1 ;
}

function jekyll_write_ddev_config() {
  local project_path="$1" line="$2" ;
  mkdir -p "${project_path}/.ddev/web-build" "${project_path}/.ddev/nginx_full" || return 1 ;
  # Ruby from the official image, into DDEV's web image (both Debian 12): its programs, its library and its headers
  # (the gems' C extensions compile against them), not the rest of /usr/local, where DDEV keeps its own Node.js.
  {
    echo "# Ruby ${JEKYLL_RUBY_VERSION} and the gems of the Jekyll site of this project, from the official image by its digest."
    echo "# Written by the Jekyll builder of the workspace; build again rather than editing by hand."
    echo "COPY --from=${JEKYLL_RUBY_IMAGE} /usr/local/bin/ /usr/local/bin/"
    echo "COPY --from=${JEKYLL_RUBY_IMAGE} /usr/local/lib/libruby.so.${JEKYLL_RUBY_VERSION} /usr/local/lib/libruby.so.${JEKYLL_RUBY_VERSION}"
    echo "COPY --from=${JEKYLL_RUBY_IMAGE} /usr/local/lib/ruby/ /usr/local/lib/ruby/"
    echo "COPY --from=${JEKYLL_RUBY_IMAGE} /usr/local/include/ruby-3.4.0/ /usr/local/include/ruby-3.4.0/"
    echo "RUN ln -sf libruby.so.${JEKYLL_RUBY_VERSION} /usr/local/lib/libruby.so.3.4 && ln -sf libruby.so.3.4 /usr/local/lib/libruby.so && ldconfig"
    jekyll_gems_run "${line}" ddev
  } > "${project_path}/.ddev/web-build/Dockerfile.jekyll" ;
  {
    echo "# The Jekyll site in this project: Ruby and the site's gems in DDEV's web container (web-build/Dockerfile.jekyll), the"
    echo "# site's source in ../${JEKYLL_SITE}/, made and built by its daemon at each start; DDEV's nginx serves ../${JEKYLL_SITE}/_site"
    echo "# (nginx_full/nginx-site.conf). Written by the Jekyll builder of the workspace; build again rather than editing by hand."
    echo "web_extra_daemons:"
    echo "  - name: jekyll"
    echo "    command: bash ${JEKYLL_IN_CONTAINER}/${JEKYLL_OWN}/jekyll-start.sh"
    echo "    directory: ${JEKYLL_IN_CONTAINER}"
  } > "${project_path}/.ddev/config.jekyll.yaml" ;
  # The plugin's own nginx config (DDEV leaves a file without its own generated mark as it is): the built site as static
  # files, an address it does not have answered with its own 404.html, no PHP.
  cat > "${project_path}/.ddev/nginx_full/nginx-site.conf" <<NGINX
# The Jekyll site of this project, served as static files from ${JEKYLL_SITE}/_site. Written by the Jekyll builder of the
# workspace (not by DDEV: no generated mark, so DDEV keeps it); build again rather than editing by hand.
server {
    listen 80 default_server;
    listen 443 ssl default_server;

    root ${JEKYLL_IN_CONTAINER}/${JEKYLL_SITE}/_site;

    ssl_certificate /etc/ssl/certs/master.crt;
    ssl_certificate_key /etc/ssl/certs/master.key;

    include /etc/nginx/monitoring.conf;

    index index.html;
    sendfile off;
    error_log /dev/stdout info;
    access_log /var/log/nginx/access.log;

    location / {
        absolute_redirect off;
        try_files \$uri \$uri/ \$uri.html =404;
    }

    # The site's own not-found page, with the status 404.
    error_page 404 /404.html;

    location ~* /\\.(?!well-known\\/) {
        deny all;
    }

    include /etc/nginx/common.d/*.conf;
    include /mnt/ddev_config/nginx/*.conf;
}
NGINX
}

function jekyll_runtime_config() {
  local line="$1" ;
  rt_claim jekyll || return 1 ;
  rt_stack image "${JEKYLL_RUBY_IMAGE}" || return 1 ;
  { echo "# The site's gems (Jekyll ${line}, its theme and plugins), their C extensions compiled, the build tools purged."
    jekyll_gems_run "${line}" ; } | rt_web_build jekyll || return 1 ;
  rt_serve "${JEKYLL_PORT}" "$(jekyll_serve_line)" ;
}

# The memory limits of the site's containers (rt_memory, webship/workspace#1044): its web container on every runtime,
# and the stack's mail catcher off DDEV (the generic stack has one; a static site sends no mail, so it is kept small).
function jekyll_memory() {
  rt_memory web "${JEKYLL_MEMORY}" || return 1 ;
  [ "${1:-ddev}" = ddev ] || rt_memory mail "${JEKYLL_MAIL_MEMORY}" ;
}

# Build the site again in its container, from this machine (through the runtime's own exec: ddev exec, or the runtime
# layer's), for its own address; --watch keeps building it as its files change, until it is stopped.
#   jekyll_build_in <project folder> [--watch]
function jekyll_build_in() {
  local project_path="$1" ; shift ;
  ( cd "${project_path}" && ddev exec bash "${JEKYLL_IN_CONTAINER}/${JEKYLL_OWN}/jekyll-build.sh" "$@" ) ;
}

# The site answers at its address (its home page), from this machine.
function jekyll_healthy() {
  local project_path="$1" url ;
  url="$(cd "${project_path}" && PROJECT_NAME="$(basename "${project_path}")" jekyll_url)" ;
  [ "$(curl -ks -o /dev/null -w '%{http_code}' --max-time 10 "${url}/")" = 200 ] ;
}

# Wait for the site to answer, up to 10 minutes (its first start makes the site and builds it).
function jekyll_wait() {
  local project_path="$1" attempt ;
  for attempt in $(seq 1 120) ; do
    jekyll_healthy "${project_path}" && return 0 ;
    sleep 5 ;
  done
  echo "The Jekyll site does not answer at its address." ;
  return 1 ;
}

function jekyll_build() {
  trim_project_name ;
  local base_url runtime line="${LINE:-${JEKYLL_DEFAULT_LINE}}" kind=demo ;
  [ "${PLAIN:-no}" = yes ] && kind=plain ;
  runtime="$(jekyll_runtime)" ;
  if ! jekyll_line_known "${line}" ; then
    echo "Jekyll ${line} is not a line this builder is proven with: ${JEKYLL_LINES}. Nothing was changed." ;
    exit 1 ;
  fi
  if [ "${RUNTIME:-_none_}" != '_none_' ] && [ "${RUNTIME}" != "${runtime}" ] ; then
    echo "--runtime ${RUNTIME} needs a Webship Workspace with the container runtimes (webship/workspace#694): update the workspace, or build on DDEV." ;
    exit 1 ;
  fi
  case " ${JEKYLL_RUNTIMES} " in
    *" ${runtime} "*) ;;
    *) echo "Jekyll builds on DDEV, Docker Compose, Podman and Kubernetes for now (--runtime ddev, docker, podman or kubernetes), not on ${runtime}: that runtime is not proven for it yet. Nothing was changed." ; exit 1 ;;
  esac
  if ! declare -F rt_memory > /dev/null ; then
    echo "The site's container is capped through the core's runtime layer (webship/workspace#1044): it needs Webship Workspace 1.0.60 or newer. Update the workspace. Nothing was changed." ;
    exit 1 ;
  fi
  if [ ${#PROJECT_NAME} -gt 40 ] || ! [[ "${PROJECT_NAME}" =~ ^[a-z0-9][a-z0-9-]*$ ]] ; then
    echo "The project name ${PROJECT_NAME} must be small letters, digits and dashes (its address and its containers take it). Nothing was changed." ;
    exit 1 ;
  fi
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;

  cd ${WORKSPACE_ROOT}/${doc_name} || exit 1 ;
  drop_database ;
  rm -rf "${PROJECT_NAME:?}" ;
  mkdir -p "${PROJECT_NAME}/${JEKYLL_SITE}/_site" ;
  cd "${project_path}" || exit 1 ;

  if [ "${runtime}" == 'ddev' ] ; then
    ddev config --project-type=php --docroot="${JEKYLL_SITE}/_site" --project-name=${PROJECT_NAME} \
      --omit-containers=db --auto < /dev/null || exit 1 ;
  else
    ddev config --project-type=generic --webserver-type=generic --docroot="" --project-name=${PROJECT_NAME} \
      --omit-containers=db --auto < /dev/null || exit 1 ;
  fi
  jekyll_write_own "${project_path}" "${line}" "${kind}" || { echo "The Jekyll site's own files could not be written." ; exit 1 ; } ;
  if [ "${runtime}" == 'ddev' ] ; then
    jekyll_write_ddev_config "${project_path}" "${line}" || exit 1 ;
  else
    jekyll_runtime_config "${line}" || { echo "The Jekyll site's stack could not be written through the runtime layer." ; exit 1 ; } ;
  fi
  base_url="$(jekyll_url)" ;
  jekyll_write_env "${project_path}" "${line}" "${kind}" "${base_url}" || { echo "The Jekyll site's settings could not be written." ; exit 1 ; } ;
  jekyll_memory "${runtime}" || { echo "The Jekyll site's memory limit could not be written through the runtime layer." ; exit 1 ; } ;

  if [ "${INSTALL}" == 'yes' ] ; then
    echo "Starting the project: Jekyll ${line} on Ruby ${JEKYLL_RUBY_VERSION}${runtime:+ on ${runtime}}; its image installs the site's gems, and its first start makes the site and builds it (some minutes)." ;
    ddev_up start -y < /dev/null || exit 1 ;
    jekyll_wait "${project_path}" || exit 1 ;
    echo "${doc_name} ${PROJECT_NAME} is served: Jekyll ${line}." ;
    echo "Go to ${base_url}   (an edit shows once the site is built again: cmd-jekyll-rebuild.sh ${PROJECT_NAME}, or cmd-jekyll-watch.sh ${PROJECT_NAME} in a screen)" ;
  else
    echo "${doc_name} ${PROJECT_NAME} is ready: Jekyll ${line}, at ${base_url} once started (its first start makes the site)." ;
    if [ "${runtime}" = 'ddev' ] ; then echo "Serve it with: cd ${PROJECT_NAME} && ddev start   (or build with --install)" ;
    else echo "Serve it with Start in its row of the dashboard (or build with --install)" ; fi
  fi
  [ "${LAUNCH}" == 'yes' ] && ddev launch ;
  cd ${WORKSPACE_ROOT}/${doc_name};
}

# Build the site of a project again (cmd-jekyll-rebuild.sh), or keep building it as its files change (cmd-jekyll-watch.sh;
# a new watch ends the one that runs, and --stop ends it: a screen closed without Ctrl-C leaves the watch running in
# the container, since the runtime's exec does not pass the close on).
function jekyll_rebuild() {
  trim_project_name ;
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;
  if ! jekyll_is_project "${project_path}" ; then
    echo "${doc_name}/${PROJECT_NAME} is not a Jekyll project of this builder. Nothing was changed." ;
    exit 1 ;
  fi
  if [ "${STOP:-no}" = yes ] ; then
    jekyll_build_in "${project_path}" --stop ;
    echo "No watch runs for ${PROJECT_NAME} now." ;
    return 0 ;
  fi
  if [ "${WATCH:-no}" = yes ] ; then
    echo "Building ${PROJECT_NAME} again on every change of its files (jekyll build --watch); stop with Ctrl-C, or cmd-jekyll-watch.sh ${PROJECT_NAME} --stop." ;
    jekyll_build_in "${project_path}" --watch ;
    return $? ;
  fi
  jekyll_build_in "${project_path}" || { echo "The site of ${PROJECT_NAME} could not be built: the lines above say why." ; exit 1 ; } ;
  echo "The site of ${PROJECT_NAME} is built again: $(cd "${project_path}" && PROJECT_NAME="${PROJECT_NAME}" jekyll_url)" ;
}

function jekyll_watch() {
  WATCH=yes jekyll_rebuild ;
}

function add_jekyll_users() {
  echo "  A static site has no users: nothing to add." ;
}

function cancel_jekyll_users() {
  echo "  A static site has no users: nothing to remove." ;
}

# ---------------------------------------------------------------------------------------------------------------------
# The step pack in the testing stack
# ---------------------------------------------------------------------------------------------------------------------

# The step pack in the testing stack of a project of this builder: the pack in package.json, its step definitions in
# cucumber.js after webship-js's own, the project's address where the scaffold has its placeholder, and its settings
# (the feed's and sitemap's paths, the crawl's caps). A static site needs nothing but its address, so the suite runs
# the same in the core's tests container on every runtime. Every part is skipped when it is already done.
function testing_configure_jekyll() {
  local project_path="$1" address ;
  jekyll_is_project "${project_path}" || return 0 ;
  if [ ! -f "${project_path}/cucumber.js" ] || [ ! -f "${project_path}/package.json" ] ; then
    echo "  Jekyll: cucumber.js is not here yet — run the testing setup again once webship-js is scaffolded." ;
    return 1 ;
  fi
  address="$(cd "${project_path}" && PROJECT_NAME="${PROJECT_NAME:-$(basename "${project_path}")}" jekyll_url)" ;
  echo "Adding the step pack for Jekyll sites (${JEKYLL_STEPS_PACKAGE} ${JEKYLL_STEPS_VERSION}).";
  python3 - "${project_path}" "${JEKYLL_STEPS_PACKAGE}" "${JEKYLL_STEPS_VERSION}" "${address}" <<'PYEOF' || return 1
import json, re, sys

project, pack, version, address = sys.argv[1:5]

pkg_file = project + '/package.json'
pkg = json.load(open(pkg_file))
if pack not in pkg.get('dependencies', {}) and pack not in pkg.get('devDependencies', {}):
    pkg.setdefault('devDependencies', {})[pack] = version
    open(pkg_file, 'w').write(json.dumps(pkg, indent=2) + '\n')
    print('  package.json: %s %s' % (pack, version))

cucumber_file = project + '/cucumber.js'
src = open(cucumber_file).read()
before = src

if ('node_modules/%s/' % pack) not in src:
    entry = "'node_modules/%s/tests/step-definitions/*.js'," % pack
    core = re.search(r"^([ \t]*)'node_modules/webship-js/tests/step-definitions/[^']*',.*$", src, re.M)
    opening = re.search(r"^([ \t]*)require:[ \t]*\[[ \t]*$", src, re.M)
    if core:
        src = src[:core.end()] + '\n' + core.group(1) + entry + src[core.end():]
    elif opening:
        src = src[:opening.end()] + '\n' + opening.group(1) + '  ' + entry + src[opening.end():]
    else:
        sys.exit("  cucumber.js has no require list this can add to. Add this line to it:\n    " + entry)
    print('  cucumber.js: the step definitions of %s' % pack)

wp = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)
if wp and not re.search(r"^\s*staticSite:\s*\{", src, re.M):
    indent = wp.group(1) + '  '
    lines = ["// The Jekyll site: its feed's and sitemap's paths, and the caps of the crawl of its internal links.",
             "staticSite: {",
             "  feed: '/feed.xml',",
             "  sitemap: '/sitemap.xml',",
             "  crawl: { maxPages: 200, seconds: 120 },",
             "},"]
    src = src[:wp.end()] + '\n' + '\n'.join(indent + l for l in lines) + src[wp.end():]
    print("  cucumber.js: the site's feed, sitemap and crawl caps")

placeholder = "process.env.LAUNCH_URL || 'http://localhost:8080'"
if address and placeholder in src:
    src = src.replace(placeholder, "process.env.LAUNCH_URL || '%s'" % address)
    print('  cucumber.js: the address of the site (%s)' % address)

if src != before:
    open(cucumber_file, 'w').write(src)
PYEOF
  local feature="$(jekyll_plugin_dir)/site.feature" ;
  if [ -f "${feature}" ] && [ ! -f "${project_path}/tests/features/site.feature" ] ; then
    mkdir -p "${project_path}/tests/features" && cp "${feature}" "${project_path}/tests/features/site.feature" && echo "  tests/features/site.feature: a first feature" ;
  fi
}
