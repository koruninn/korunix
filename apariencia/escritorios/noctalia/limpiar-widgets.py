import re
import sys
import tomllib
from pathlib import Path

path = Path(sys.argv[1])
source = path.read_text()
try:
    widgets = tomllib.loads(source).get("widget", {})
except tomllib.TOMLDecodeError:
    sys.exit(0)

removed = {
    name for name, widget in widgets.items()
    if isinstance(widget, dict) and widget.get("type") == "icefish/phone-connect:bar"
}
if not removed:
    sys.exit(0)

lines = []
skip = False
for line in source.splitlines(keepends=True):
    if re.match(r"^\s*\[", line):
        try:
            section = tomllib.loads(line)
        except tomllib.TOMLDecodeError:
            pass
        else:
            if section:
                widget_section = section.get("widget", {})
                skip = isinstance(widget_section, dict) and bool(removed.intersection(widget_section))
    if not skip:
        lines.append(line)

path.write_text("".join(lines))
