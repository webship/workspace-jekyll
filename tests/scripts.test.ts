import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const FUNCTIONS = path.join(PKG, 'scripts', 'functions', 'fun-jekyll.sh');
const STAND_INS = path.join(PKG, 'tests', 'fixtures', 'stand-ins.sh');
const read = (f: string) => fs.readFileSync(path.join(PKG, f), 'utf8');
const tmp = (name: string) => fs.mkdtempSync(path.join(os.tmpdir(), `jekyll-${name}-`));
const RUBY = 'docker.io/library/ruby@sha256:b9ca1b2b1f19a50b4f496c5c3af813151dd03a19ee053c157c4ee569c1e581bb';

// The cucumber.js webship-js 2.0.19 scaffolds (bin/init-webship.js), as far as the testing hook reads it.
const SCAFFOLD = `module.exports = {
  default: {
    timeout: 30000,
    requireModule: ['tsx/cjs'],
    require: [
      'node_modules/webship-js/tests/step-definitions/**/*.js',          // Webship-js core step definitions.
      'tests/step-definitions/**/*.js',                                  // Your custom step definitions.
    ],
    paths: ['tests/features/**/*.feature'],
    worldParameters: {
      launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',
      selectors: {
        css: {},
      },
    },
  },
};
`;

/** Run bash with the stand-ins and the plugin's functions sourced; every call of a stand-in is written to LOG. */
function bash(script: string, env: Record<string, string> = {}) {
  const dir = tmp('run');
  const log = path.join(dir, 'calls.log');
  const r = spawnSync('bash', ['-c', `source ${STAND_INS}\nsource ${FUNCTIONS}\n${script}`], { encoding: 'utf8', cwd: env.CWD || dir, env: { ...process.env, LOG: log, ...env } });
  const calls = fs.existsSync(log) ? fs.readFileSync(log, 'utf8') : '';
  return { status: r.status, stdout: r.stdout, stderr: r.stderr, calls, dir };
}

/** A workspace with the tooling folder the installer would have filled, and a project folder. */
function workspace(kind: 'jekyll' | 'drupal') {
  const root = tmp('ws');
  const dir = path.join(root, 'dev', 'jk1');
  fs.mkdirSync(path.join(dir, '.ddev'), { recursive: true });
  fs.writeFileSync(path.join(dir, '.ddev', 'config.yaml'), `name: jk1\ntype: ${kind === 'drupal' ? 'drupal11' : 'php'}\n`);
  if (kind !== 'drupal') fs.writeFileSync(path.join(dir, '.ddev', 'config.jekyll.yaml'), '# Jekyll in this project.\n');
  fs.writeFileSync(path.join(dir, 'cucumber.js'), SCAFFOLD);
  fs.writeFileSync(path.join(dir, 'package.json'), JSON.stringify({ name: 'jk1', devDependencies: { 'webship-js': '^2.0.20' } }, null, 2));
  const scripts = path.join(root, 'core', 'scripts');
  const plug = path.join(scripts, 'plugins', 'jekyll');
  fs.mkdirSync(plug, { recursive: true });
  for (const f of ['testing/site.feature', 'scripts/jekyll-start.sh', 'scripts/jekyll-build.sh', 'scripts/jekyll-demo-site.sh']) {
    fs.copyFileSync(path.join(PKG, f), path.join(plug, path.basename(f)));
  }
  return { root, dir, scripts };
}

function loadConfig(file: string, env: Record<string, string> = {}) {
  const r = spawnSync(process.execPath, ['-e', 'process.stdout.write(JSON.stringify(require(process.argv[1])))', file], { encoding: 'utf8', env: { ...process.env, ...env } });
  assert.strictEqual(r.status, 0, r.stderr);
  return JSON.parse(r.stdout);
}

// The site answers at once: no container is asked.
const HEALTHY = `jekyll_healthy() { echo "healthy $1" >> "$LOG" ; return 0 ; } ;`;

test('no users: a static site has none, and the user tools say so', () => {
  const r = bash('set_jekyll_users ; echo "users=${#users[@]}" ; add_jekyll_users ; cancel_jekyll_users');
  assert.strictEqual(r.status, 0, r.stderr);
  assert.match(r.stdout, /^users=0$/m);
  assert.match(r.stdout, /A static site has no users: nothing to add\./);
  assert.match(r.stdout, /A static site has no users: nothing to remove\./);
});

test('the testing hook adds the step pack, its settings, the address and a first feature, once', () => {
  const { dir, scripts } = workspace('jekyll');
  const r = bash(`testing_configure_jekyll ${dir}`, { WORKSPACE_SCRIPTS: scripts, PROJECT_NAME: 'jk1' });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.strictEqual(JSON.parse(fs.readFileSync(path.join(dir, 'package.json'), 'utf8')).devDependencies['@webship-js/jekyll-steps'], '^2.0.0');
  const config = loadConfig(path.join(dir, 'cucumber.js')).default;
  assert.ok(config.require.includes('node_modules/@webship-js/jekyll-steps/tests/step-definitions/*.js'));
  assert.ok(config.require.indexOf('node_modules/@webship-js/jekyll-steps/tests/step-definitions/*.js') > config.require.indexOf('node_modules/webship-js/tests/step-definitions/**/*.js'), 'after webship-js\'s own');
  assert.deepStrictEqual(config.worldParameters.staticSite, { feed: '/feed.xml', sitemap: '/sitemap.xml', crawl: { maxPages: 200, seconds: 120 } });
  assert.strictEqual(config.worldParameters.launchUrl, 'https://jk1.ddev.site');
  assert.ok(fs.existsSync(path.join(dir, 'tests', 'features', 'site.feature')));
  const again = bash(`testing_configure_jekyll ${dir}`, { WORKSPACE_SCRIPTS: scripts, PROJECT_NAME: 'jk1' });
  assert.doesNotMatch(again.stdout, /cucumber\.js:|package\.json:|site\.feature/, 'a second run adds nothing');
});

test('the testing hook leaves any other project alone', () => {
  const { dir, scripts } = workspace('drupal');
  const r = bash(`testing_configure_jekyll ${dir}`, { WORKSPACE_SCRIPTS: scripts });
  assert.strictEqual(r.status, 0);
  assert.strictEqual(r.stdout, '');
});

test('a new project on DDEV: Ruby and the site\'s gems in the web image (no compiler kept), nginx serving the built site, its settings, started and waited for', () => {
  const { root, scripts } = workspace('drupal');
  const r = bash(`${HEALTHY} jekyll_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'jk2', INSTALL: 'yes', LINE: '4.3.4' });
  assert.strictEqual(r.status, 0, r.stdout + r.stderr);
  const dir = path.join(root, 'dev', 'jk2');
  const own = path.join(dir, '.webship-jekyll');
  assert.strictEqual(fs.statSync(own).mode & 0o777, 0o700);
  for (const f of ['jekyll-start.sh', 'jekyll-build.sh', 'jekyll-demo-site.sh']) assert.ok(fs.existsSync(path.join(own, f)), f);
  assert.ok(fs.existsSync(path.join(dir, 'site', '_site')), 'the docroot is there before the first start');
  const env = fs.readFileSync(path.join(own, 'env.sh'), 'utf8');
  for (const line of ['JEKYLL_LINE=4.3.4', 'JEKYLL_SITE_KIND=demo', 'SITE_URL=https://jk2.ddev.site', 'JEKYLL_ENV=production', 'BUNDLE_PATH__SYSTEM=true',
    'GEM_HOME=/var/www/html/.webship-jekyll/gems', 'GEM_PATH=/var/www/html/.webship-jekyll/gems:/opt/webship-jekyll/gems']) {
    assert.ok(env.split('\n').includes(line), line);
  }
  assert.strictEqual(fs.readFileSync(path.join(own, '_config.workspace.yml'), 'utf8'), 'url: "https://jk2.ddev.site"\n', 'every build carries the project\'s address');
  const docker = fs.readFileSync(path.join(dir, '.ddev', 'web-build', 'Dockerfile.jekyll'), 'utf8');
  assert.ok(docker.includes(`COPY --from=${RUBY} /usr/local/lib/ruby/ /usr/local/lib/ruby/`));
  assert.match(docker, /apt-get install -y --no-install-recommends libyaml-0-2 libffi8 libgmp10 build-essential/);
  assert.match(docker, /gem install --no-document --install-dir \/opt\/webship-jekyll\/gems jekyll:4\.3\.4 minima:2\.5\.2 /);
  assert.match(docker, /apt-get purge -y --auto-remove build-essential/);
  assert.match(docker, /find \/etc\/apt\/sources\.list\.d -type f ! -name debian\.sources/, 'Debian\'s own archive only, for the one RUN');
  const conf = fs.readFileSync(path.join(dir, '.ddev', 'config.jekyll.yaml'), 'utf8');
  assert.match(conf, /command: bash \/var\/www\/html\/\.webship-jekyll\/jekyll-start\.sh$/m, 'the daemon makes and builds the site (no serve: nginx serves it)');
  const nginx = fs.readFileSync(path.join(dir, '.ddev', 'nginx_full', 'nginx-site.conf'), 'utf8');
  assert.match(nginx, /root \/var\/www\/html\/site\/_site;/);
  assert.match(nginx, /try_files \$uri \$uri\/ \$uri\.html =404;/);
  assert.match(nginx, /error_page 404 \/404\.html;/);
  assert.doesNotMatch(nginx, /ddev-generated|fastcgi/);
  assert.match(r.calls, /ddev config --project-type=php --docroot=site\/_site --project-name=jk2 --omit-containers=db --auto[\s\S]*ddev start -y\n[\s\S]*healthy /);
  assert.match(r.calls, /^rt_memory web 512m$/m, 'DDEV\'s web container capped through the core');
  assert.doesNotMatch(r.calls, /^rt_memory mail/m, 'DDEV\'s mail catcher is in the web container');
});

test('--plain: a bare jekyll new site', () => {
  const { root, scripts } = workspace('drupal');
  const r = bash('jekyll_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'jk3', PLAIN: 'yes' });
  assert.strictEqual(r.status, 0, r.stdout + r.stderr);
  assert.match(fs.readFileSync(path.join(root, 'dev', 'jk3', '.webship-jekyll', 'env.sh'), 'utf8'), /^JEKYLL_SITE_KIND=plain$/m);
  assert.match(read('scripts/jekyll-start.sh'), /jekyll "_\$\{JEKYLL_LINE\}_" new site --skip-bundle/);
});

test('an older Workspace, without the core\'s memory limit: said, before anything is made', () => {
  const { root, scripts } = workspace('drupal');
  const r = bash('unset -f rt_memory ; jekyll_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'jk6' });
  assert.strictEqual(r.status, 1);
  assert.match(r.stdout, /needs Webship Workspace 1\.0\.60 or newer/);
  assert.doesNotMatch(r.calls, /ddev config/);
});

test('an unproven line, a bad name or an unproven runtime stop the build before anything is made', () => {
  const { root, scripts } = workspace('drupal');
  for (const env of [{ LINE: '4.2.2' }, { PROJECT_NAME: 'Bad_Name' }] as Record<string, string>[]) {
    const r = bash('jekyll_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'jk4', ...env });
    assert.strictEqual(r.status, 1, JSON.stringify(env));
    assert.doesNotMatch(r.calls, /drop_database|ddev config/);
  }
  const r = bash('runtime_of() { echo lando ; } ; jekyll_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'jk4' });
  assert.match(r.stdout, /not proven for it yet/);
});

for (const rt of ['docker', 'podman']) {
  test(`on ${rt}: the official Ruby image as the stack, the site's gems compiled into it, its start serving the built site`, () => {
    const { root, scripts } = workspace('drupal');
    const stubs = `runtime_of() { echo ${rt} ; } ; rt_url() { echo http://127.0.0.1:8600 ; } ; rt_claim() { echo "rt_claim $*" >> "$LOG" ; } ; rt_stack() { echo "rt_stack $*" >> "$LOG" ; } ; rt_serve() { echo "rt_serve $*" >> "$LOG" ; } ; rt_web_build() { echo "rt_web_build $1: $(grep -v '^#' | tr '\\n' ' ')" >> "$LOG" ; } ;`;
    const r = bash(`${stubs} jekyll_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'jk5' });
    assert.strictEqual(r.status, 0, r.stdout + r.stderr);
    assert.match(r.calls, /ddev config --project-type=generic --webserver-type=generic --docroot= --project-name=jk5 --omit-containers=db/);
    assert.match(r.calls, /^rt_claim jekyll$/m);
    assert.ok(r.calls.includes(`rt_stack image ${RUBY}\n`));
    assert.match(r.calls, /^rt_web_build jekyll: RUN apt-get update && apt-get install -y --no-install-recommends build-essential .* gem install --no-document --install-dir \/opt\/webship-jekyll\/gems jekyll:4\.4\.1 .* apt-get purge -y --auto-remove build-essential/m);
    assert.doesNotMatch(r.calls, /debian\.sources/, 'the official image lists Debian\'s archive only: nothing to set aside');
    assert.match(r.calls, /^rt_serve 4000 exec bash \.\/\.webship-jekyll\/jekyll-start\.sh serve$/m);
    assert.match(r.calls, /^rt_memory web 512m\nrt_memory mail 128m$/m, 'the web container and the stack\'s mail catcher capped through the core');
    assert.match(fs.readFileSync(path.join(root, 'dev', 'jk5', '.webship-jekyll', 'env.sh'), 'utf8'), /^SITE_URL=http:\/\/127\.0\.0\.1:8600$/m);
    assert.doesNotMatch(r.calls + r.stdout, /ddev\.site/);
  });
}

test('the site built again, or on every change: in its container, through the runtime\'s own exec; any other project refused', () => {
  const { root, scripts } = workspace('jekyll');
  const r = bash('jekyll_rebuild', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'jk1' });
  assert.strictEqual(r.status, 0, r.stdout + r.stderr);
  assert.match(r.calls, /^ddev exec bash \/var\/www\/html\/\.webship-jekyll\/jekyll-build\.sh$/m);
  assert.match(r.stdout, /is built again: https:\/\/jk1\.ddev\.site/);
  const w = bash('jekyll_watch', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'jk1' });
  assert.match(w.calls, /^ddev exec bash \/var\/www\/html\/\.webship-jekyll\/jekyll-build\.sh --watch$/m);
  const stop = bash('STOP=yes jekyll_watch', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'jk1' });
  assert.match(stop.calls, /^ddev exec bash \/var\/www\/html\/\.webship-jekyll\/jekyll-build\.sh --stop$/m);
  assert.doesNotMatch(stop.calls, /--watch/, '--stop starts no watch');
  const build = read('scripts/jekyll-build.sh');
  assert.match(build, /watch\.pid/, 'the watch keeps its pid');
  assert.match(build, /grep -q 'jekyll build'/, 'and only a jekyll build of that pid is ended');
  const other = workspace('drupal');
  const n = bash('jekyll_rebuild', { WORKSPACE_SCRIPTS: other.scripts, WORKSPACE_ROOT: other.root, doc_name: 'dev', PROJECT_NAME: 'jk1' });
  assert.strictEqual(n.status, 1);
  assert.match(n.stdout, /is not a Jekyll project of this builder/);
  assert.doesNotMatch(n.calls, /ddev exec/);
});

test('the first feature names no platform in the words of a step, and passes on a plain site too', () => {
  const lines = read('testing/site.feature').split('\n').filter((l) => /^\s*(Given|When|Then|And|But) /.test(l));
  assert.ok(lines.length >= 5);
  for (const s of lines) assert.doesNotMatch(s, /jekyll|ruby/i, s);
  assert.doesNotMatch(read('testing/site.feature'), /sitemap should|pager|Page not found/, 'nothing a bare jekyll new site lacks');
});
