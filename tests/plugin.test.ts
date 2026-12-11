import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import path from 'path';
import { spawnSync } from 'child_process';

import { register, assistantContext, PLATFORM, COMMANDS, AGENTS } from '../src/index';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const read = (f: string) => fs.readFileSync(path.join(PKG, f), 'utf8');
const manifest = JSON.parse(read('package.json')).workspacePlugin;

test('the manifest names the plugin, and every file it names ships', () => {
  assert.strictEqual(manifest.name, PLATFORM);
  const named = [...manifest.commands.files, ...manifest.scripts.functions, ...manifest.scripts.args, ...manifest.scripts.machine,
    ...manifest.ai.agents, ...manifest.ai.skills, ...manifest.ai.commands, ...manifest.ai.prompts, ...manifest.features];
  for (const f of named) assert.ok(fs.existsSync(path.join(PKG, f)), `${f} is in the package`);
  assert.deepStrictEqual(manifest.commands.files.map((f: string) => path.basename(f)), COMMANDS);
  assert.deepStrictEqual(manifest.ai.agents.map((f: string) => path.basename(f, '.md')), AGENTS);
  assert.deepStrictEqual(manifest.commands.types, ['sites'], 'the commands go to sites folders only');
  const files: string[] = JSON.parse(read('package.json')).files;
  for (const f of named) assert.ok(files.includes(f.split('/')[0]), `${f} is published with the package`);
  assert.match(manifest.featuresSite, /^cmd-jekyll-project\.sh ci-jekyll --install --runtime docker$/, 'CI builds the app on Docker Compose for the features');
});

test('the builder finds the workspace by itself, names its folder, and sources its args from where the installer puts them', () => {
  for (const f of manifest.commands.files) {
    const src = read(f);
    assert.match(src, /^#!\/usr\/bin\/env bash/, `${f} is a bash script`);
    assert.match(src, /WORKSPACE_SCRIPTS="\$\{WORKSPACE_SCRIPTS:-\$\(cd "\$\(dirname "\$\{BASH_SOURCE\[0\]\}"\)\/\.\.\/core\/scripts" && pwd\)\}"/, `${f} locates the tooling from its own path`);
    assert.match(src, /workspace\.__WORKSPACE__\.settings\.yml/, `${f} loads the settings of the folder it is installed into`);
    assert.match(src, /source \$\{WORKSPACE_SCRIPTS\}\/plugins\/jekyll\/args\/arg-[a-z-]+\.sh \|\| exit 1 ;/, `${f} reads its arguments from the plugin's args`);
    const last = src.trim().split('\n').pop() as string;
    assert.match(read('scripts/functions/fun-jekyll.sh'), new RegExp(`^function ${last.replace(/ ;$/, '')}\\(\\)`, 'm'), `${f} ends by calling a function the plugin defines`);
  }
  assert.match(read('commands/cmd-jekyll-project.sh'), /^# workspace-name: Jekyll \(static site generator\)$/m, 'the builder carries the name the Build list shows');
});

test('every shell script parses', () => {
  for (const f of [...manifest.commands.files, ...manifest.scripts.functions, ...manifest.scripts.args]) {
    const r = spawnSync('bash', ['-n', path.join(PKG, f)], { encoding: 'utf8' });
    assert.strictEqual(r.status, 0, `${f}: ${r.stderr}`);
  }
});

test('the functions carry the names the core\'s tools look for, and run the official Ruby image by digest', () => {
  const src = read('scripts/functions/fun-jekyll.sh');
  for (const fn of ['set_jekyll_users', 'add_jekyll_users', 'cancel_jekyll_users', 'testing_configure_jekyll', 'jekyll_build',
    'jekyll_rebuild', 'jekyll_watch', 'jekyll_is_project']) {
    assert.match(src, new RegExp(`^function ${fn}\\(\\) \\{`, 'm'), `${fn} is defined`);
  }
  for (const fn of ['jekyll_export_db', 'jekyll_import_db', 'jekyll_db_extension']) {
    assert.doesNotMatch(src, new RegExp(`^function ${fn}\\(`, 'm'), `no database hook: a static site has no database (${fn})`);
  }
  assert.match(src, /--project-type=php --docroot="\$\{JEKYLL_SITE\}\/_site"/, 'on DDEV, DDEV\'s nginx serves the built site');
  assert.match(src, /--omit-containers=db/, 'DDEV\'s db is omitted: a static site has none');
  assert.match(src, /^readonly JEKYLL_RUBY_IMAGE='docker\.io\/library\/ruby@sha256:b9ca1b2b1f19a50b4f496c5c3af813151dd03a19ee053c157c4ee569c1e581bb';/m, 'Ruby 3.4.13 pinned by digest');
  assert.match(src, /^readonly JEKYLL_LINES='4\.4\.1 4\.3\.4';$/m, 'the two lines');
  assert.match(src, /^readonly JEKYLL_SITE_GEMS='[^']*csv:[0-9.]+[^']*base64:[0-9.]+[^']*bigdecimal:[0-9.]+';$/m, 'csv, base64 and bigdecimal for Jekyll and Liquid on Ruby 3.4, pinned');
  for (const g of read('scripts/functions/fun-jekyll.sh').match(/^readonly JEKYLL_SITE_GEMS='([^']*)'/m)![1].split(' ')) assert.match(g, /^[a-z0-9_-]+:[0-9.]+$/, `${g} is pinned`);
  assert.doesNotMatch(src, /:latest\b|@latest\b/, 'nothing is taken at latest');
  assert.match(src, /^readonly JEKYLL_STEPS_VERSION='\^2\.0\.\d+';$/m, 'the testing setup takes the pack\'s release line');
  assert.doesNotMatch(src, /ddev stop -y/, 'ddev stop takes no -y');
  // The build tools come and go in one RUN: the image keeps no compiler.
  assert.match(src, /apt-get install -y --no-install-recommends [^"]*build-essential/);
  assert.match(src, /apt-get purge -y --auto-remove build-essential/);
  // DDEV: Ruby from the official image into DDEV's web image, its own programs only (DDEV keeps Node.js in /usr/local).
  assert.match(src, /COPY --from=\$\{JEKYLL_RUBY_IMAGE\} \/usr\/local\/lib\/ruby\/ \/usr\/local\/lib\/ruby\//);
  assert.doesNotMatch(src, /COPY --from=\$\{JEKYLL_RUBY_IMAGE\} \/usr\/local\/ \/usr\/local\//, 'not the whole of /usr/local');
  assert.match(src, /web_extra_daemons:/);
  assert.match(src, /error_page 404 \/404\.html;/, 'nginx answers a missing address with the site\'s own 404 page');
  assert.doesNotMatch(src, /#ddev-generated/, 'the nginx config carries no DDEV mark, so DDEV keeps it');
  // Off DDEV: the generic stack on the image, served by jekyll serve.
  assert.match(src, /rt_stack image "\$\{JEKYLL_RUBY_IMAGE\}"/);
  assert.match(src, /rt_serve "\$\{JEKYLL_PORT\}"/);
  for (const line of src.split('\n')) {
    if (/^\s*(gem|bundle|jekyll|ruby) /.test(line)) assert.fail(`a tool of the site runs on the host: ${line.trim()}`);
  }
});

test('the start and build scripts: the site made once, built for its own address, served off DDEV, watched on request', () => {
  const start = read('scripts/jekyll-start.sh');
  assert.match(start, /^set -a ; \. \.\/\.webship-jekyll\/env\.sh ; set \+a$/m, 'the builds\' settings');
  assert.match(start, /\[ ! -f site\/_config\.yml \]/, 'made once');
  assert.match(start, /rm -rf site && mv site\.new\/site site/, 'moved into place only once whole');
  assert.match(start, /jekyll-build\.sh/, 'built at each start');
  assert.match(start, /exec bundle exec jekyll serve --host 0\.0\.0\.0 --port 4000 --no-watch --skip-initial-build/, 'served off DDEV as the main process');
  assert.match(start, /^exec sleep infinity$/m, 'on DDEV the daemon stays, so it is not started again');
  const build = read('scripts/jekyll-build.sh');
  assert.match(build, /--config "_config\.yml,\.\.\/\.webship-jekyll\/_config\.workspace\.yml"/, 'the project\'s address after the site\'s own config');
  assert.match(build, /bundle install --local --quiet 2> \/dev\/null \|\| bundle install --prefer-local/, 'the image\'s gems first, nothing fetched; rubygems.org only for a gem the site adds');
  assert.match(build, /"\$@"/, 'the watch passes --watch on');
  const site = read('scripts/jekyll-demo-site.sh');
  const pack = path.join(PKG, '..', 'jekyll-steps', 'demo', 'jekyll-demo-site.sh');
  if (fs.existsSync(pack)) assert.strictEqual(site, fs.readFileSync(pack, 'utf8'), 'the same site as the step pack\'s demo');
  assert.match(site, /gem "csv"\ngem "base64"\ngem "bigdecimal"/, 'csv, base64 and bigdecimal in the Gemfile');
  assert.match(read('scripts/jekyll-start.sh'), /gem "csv"\\ngem "base64"\\ngem "bigdecimal"/, 'and in a plain site\'s Gemfile');
  assert.match(site, /published: false/);
  assert.match(site, /_drafts/);
  assert.match(site, /2099-01-01/);
  assert.doesNotMatch(site.replace(/127\.0\.0\.[12]/g, ''), /https?:\/\/(?!localhost|SITE_URL)[a-z0-9]/, 'nothing is asked of another site');
});

test('register() adds the assistant context and nothing else', () => {
  const calls: string[] = [];
  const api: any = { name: 'jekyll', addAssistantContext: (fn: () => string) => calls.push(fn()) };
  register(api);
  assert.strictEqual(calls.length, 1);
  assert.strictEqual(calls[0], assistantContext());
  for (const c of COMMANDS) assert.ok(calls[0].includes(c), `the assistant is told about ${c}`);
  for (const a of AGENTS) assert.ok(calls[0].includes(a), `the assistant is told about ${a}`);
  assert.ok(calls[0].includes('cmd-tools-testing.sh <name>'), 'and how a site gets the step pack');
  assert.ok(calls[0].includes('built again'), 'and that an edit shows once the site is built again');
});

test('the docs say container-based, name only what ships, and carry no personal value', () => {
  const docs = ['README.md', ...manifest.ai.agents, 'scripts/functions/fun-jekyll.sh'];
  for (const f of docs) {
    const src = read(f);
    assert.doesNotMatch(src, /DDEV-only/i, `${f}: the workspace is container-based, DDEV by default`);
    assert.doesNotMatch(src, /\/home\/(?!YOUR_USER)[a-z]/, `${f} carries no personal path`);
    const mails = src.match(/[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[a-z]{2,}/g) || [];
    for (const m of mails) assert.match(m, /@example\.(com|org)$/, `${f}: ${m} is not an example address`);
  }
  for (const c of COMMANDS) assert.ok(read('README.md').includes(c), `the README lists ${c}`);
});
