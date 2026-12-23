/**
 * Checks `blank-password-guard.cjs` without starting a browser: it starts Node itself with a browser's
 * profile argument. Run it with `node chrome/blank-password-guard-test.cjs`.
 */
'use strict'

const assert = require('node:assert/strict')
const { spawnSync } = require('node:child_process')
const fs = require('node:fs')
const os = require('node:os')
const path = require('node:path')

const guard = path.join(__dirname, 'blank-password-guard.cjs')
const onWindows = process.platform === 'win32'

/** Starts a process the way a browser is started, with the guard loaded, from a CommonJS or an ES module. */
function startWithProfile(profile, moduleKind = 'commonjs') {
  const start =
    moduleKind === 'module'
      ? `import { spawn } from 'node:child_process'; spawn(process.execPath, ['-e', '', '--', process.argv[1]])`
      : `require('node:child_process').spawn(process.execPath, ['-e', '', '--', process.argv[1]])`
  const run = spawnSync(process.execPath, ['--require', guard, `--input-type=${moduleKind}`, '-e', start, '--', `--user-data-dir=${profile}`], { encoding: 'utf8' })
  assert.equal(run.status, 0, run.stderr)
}

function newFolder() {
  return fs.mkdtempSync(path.join(os.tmpdir(), 'chrome-blank-password-guard-test-'))
}

const tests = {
  'a new profile gets the answer before the browser starts'() {
    const profile = path.join(newFolder(), 'profile')
    startWithProfile(profile)
    if (!onWindows) return assert.equal(fs.existsSync(profile), false)
    const { password_manager: answer } = JSON.parse(fs.readFileSync(path.join(profile, 'Local State'), 'utf8'))
    assert.equal(answer.os_password_blank, false)
    assert.equal(typeof answer.os_password_last_changed, 'string')
    assert.match(answer.os_password_last_changed, /^\d{17}$/)
  },
  'a browser started from an ES module gets it too'() {
    const profile = newFolder()
    startWithProfile(profile, 'module')
    assert.equal(fs.existsSync(path.join(profile, 'Local State')), onWindows)
  },
  'a profile a browser has used before stays as it is'() {
    const profile = newFolder()
    fs.writeFileSync(path.join(profile, 'Local State'), '{"kept":true}')
    startWithProfile(profile)
    assert.equal(fs.readFileSync(path.join(profile, 'Local State'), 'utf8'), '{"kept":true}')
  },
  'a profile path that is not absolute is left alone'() {
    const folder = newFolder()
    const before = fs.readdirSync(process.cwd()).length
    startWithProfile('relative-profile')
    assert.equal(fs.readdirSync(process.cwd()).length, before)
    assert.deepEqual(fs.readdirSync(folder), [])
  },
}

let failed = 0
for (const [name, test] of Object.entries(tests)) {
  try {
    test()
    console.log(`ok    ${name}`)
  } catch (error) {
    failed++
    console.log(`FAIL  ${name}\n${error.message}`)
  }
}
console.log(failed ? `${failed} failed` : 'all passed')
process.exit(failed ? 1 : 0)
