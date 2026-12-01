#!/bin/bash
cargo watch --use-shell "/bin/bash" -x test -s "notify-send '✅ Tests Passed' -h string:x-canonical-private-synchronous:cargotests || notify-send '☠️ Tests Failed' -h string:x-canonical-private-synchronous:cargotests"

