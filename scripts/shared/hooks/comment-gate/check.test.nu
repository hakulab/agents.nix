#!/usr/bin/env nu

# ==================================================================================================
# Comment Gate Core Tests
# ==================================================================================================

use std/assert
use std-rfc/str
use test-runner.testlib.nu [run-script]

const SCRIPT_DIR = path self "."
const SCRIPT = ($SCRIPT_DIR | path join "check.nu")

def run-check [edits: list<record>, env_vars: record]: nothing -> record {
  let dir = (mktemp -d)
  let config_file = ($dir | path join "config.json")

  {
    modelCall: ($env.NU_TEST_STUBS | path join "model-call")
    model: "test-model"
    prompt: "Check comments."
  }
  | to json
  | save $config_file

  let run = with-env $env_vars {
    $edits
    | to json
    | run-script $SCRIPT --config $config_file
  }
  assert equal $run.exit_code 0 $run.stderr

  $run.stdout | from json
}

def "test comment gate core prefilters non-comment edits without calling the model" [] {
  let edits = [
    {
      path: "/repo/README.md"
      text: "# Heading\n\nBody text."
    }
    {
      path: "/repo/load.py"
      text: "def load(path):\n    return open(path).read()\n"
    }
  ]

  assert equal (run-check $edits {STUB_ERROR: "should not be called"}) {status: "pass"}
}

def "test comment gate core parses verdicts and reports errors" [] {
  let edits = [
    {
      path: "/repo/load.py"
      text: (
        "
        def load(path):
            # Open the file and read it
            return open(path).read()
        "
        | str dedent
      )
    }
  ]

  assert equal (run-check $edits {STUB_REPLY: "ok: true"}) {status: "pass"}

  let reject = (run-check $edits {STUB_REPLY: "- Quote: `# Open the file`\n\nok: false"})
  assert equal $reject.status "reject"
  assert ($reject.message | str contains "- Quote: `# Open the file`")

  let missing = (run-check $edits {STUB_REPLY: "Looks fine."})
  assert equal $missing.status "error"
  assert equal $missing.problem "the model's reply carries no verdict"

  let timeout = "model-call: curl: (28) Connection timed out"
  let failed = (run-check $edits {STUB_ERROR: $timeout})
  assert equal $failed.status "error"
  assert equal $failed.problem $timeout
  assert ($failed.message | str contains $timeout)
}
