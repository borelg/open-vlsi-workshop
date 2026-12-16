#!/usr/bin/env bash
# Independent edge tests: workshop.yaml / sdk.yaml against Workshop docs
# ground truth (tester-authored). schema.json = Workshop definition schema;
# schema-sdk.json is the BUILT-SDK runtime metadata schema, so only its
# DesktopPlug $def applies to a sketch plug (sketch sdk.yaml requires name only).
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
source tests/lib.sh

DOCS=.research-tmp/workshop/docs/reference/definition-files

check "workshop.yaml validates against docs schema.json" \
  python3 - "$DOCS/schema.json" <<'EOF'
import sys, json, yaml, jsonschema
schema = json.load(open(sys.argv[1]))
doc = yaml.safe_load(open('workshop.yaml'))
jsonschema.validate(doc, schema)
EOF

check "workshop.yaml keeps opencode and adds project-vlsi" \
  python3 - <<'EOF'
import yaml
doc = yaml.safe_load(open('workshop.yaml'))
names = [s['name'] for s in doc['sdks']]
assert names == ['opencode', 'project-vlsi'], names
assert doc['name'] == 'open-vlsi-workshop'
assert doc['base'] == 'ubuntu@24.04'
EOF

check "project-vlsi resolves to existing .workshop/vlsi/sdk.yaml" \
  test -f .workshop/vlsi/sdk.yaml

check "sdk.yaml name is vlsi (sketch: only name required)" \
  python3 - <<'EOF'
import yaml
doc = yaml.safe_load(open('.workshop/vlsi/sdk.yaml'))
assert doc['name'] == 'vlsi', doc
assert 'parts' not in doc and 'platforms' not in doc
EOF

check "desktop plug matches docs DesktopPlug schema (name+interface only)" \
  python3 - "$DOCS/schema-sdk.json" <<'EOF'
import sys, json, yaml, jsonschema
schema = json.load(open(sys.argv[1]))
doc = yaml.safe_load(open('.workshop/vlsi/sdk.yaml'))
plugs = doc['plugs']
assert list(plugs) == ['desktop'], plugs  # plug name MUST be 'desktop'
jsonschema.validate(plugs['desktop'], schema['$defs']['DesktopPlug'])
assert plugs['desktop'] == {'interface': 'desktop'}
EOF

finish