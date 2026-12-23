/**
 * Keeps a browser that Node starts from locking the Windows account.
 *
 * On a profile folder it has never used, Chrome and Chromium test whether the Windows password is blank by signing
 * in with an empty one. Windows counts that as a failed sign-in, and by default ten of them within ten minutes lock
 * the account. Browser tests and screenshot scripts start on a new profile every time, so ten runs are enough.
 * Chrome keeps the answer in the profile's `Local State` file and does not ask again while it is there, so this
 * writes that answer into a new profile before the browser starts.
 *
 * It is loaded into every Node process through NODE_OPTIONS (`install-blank-password-guard.ps1`) and does
 * nothing outside Windows.
 *
 * TODO: this only sees a browser that Node starts with `child_process.spawn`, which is how Playwright, Puppeteer and
 * chrome-launcher start theirs. A browser started another way (from Python, Bun, a WebDriver server, `execFile`)
 * still makes the check; a fix in Chromium itself would cover them all.
 */
'use strict'

const childProcess = require('node:child_process')
const fs = require('node:fs')
const { syncBuiltinESMExports } = require('node:module')
const path = require('node:path')

const PROFILE_FLAG = '--user-data-dir='
const MILLISECONDS_FROM_1601_TO_1970 = 11644473600000

/** What Chrome stores after its own check: the password is not blank, as of now. Chrome reads the time, in microseconds since 1601, from a string. */
function blankPasswordAnswer() {
  const checkedAt = String((Date.now() + MILLISECONDS_FROM_1601_TO_1970) * 1000)
  return JSON.stringify({ password_manager: { os_password_blank: false, os_password_last_changed: checkedAt } })
}

/** Writes the answer into the profile folder named in a browser's arguments, unless a browser has used that profile before. */
function answerBlankPasswordCheck(args) {
  const flag = Array.isArray(args) && args.find((arg) => typeof arg === 'string' && arg.startsWith(PROFILE_FLAG))
  if (!flag) return
  const profile = flag.slice(PROFILE_FLAG.length)
  const localState = path.join(profile, 'Local State')
  if (!path.isAbsolute(profile) || fs.existsSync(localState)) return
  fs.mkdirSync(profile, { recursive: true })
  fs.writeFileSync(localState, blankPasswordAnswer())
}

if (process.platform === 'win32') {
  const spawn = childProcess.spawn
  childProcess.spawn = function (command, args, ...rest) {
    answerBlankPasswordCheck(args)
    return spawn.call(this, command, args, ...rest)
  }
  syncBuiltinESMExports()
}
