#!/usr/bin/env python3
"""Keep the Ally's internal panel below external displays in GNOME monitors.xml."""
from __future__ import annotations

import os
import shutil
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path


def text(node: ET.Element, name: str, default: str = "") -> str:
    value = node.findtext(name)
    return value.strip() if value else default


def set_text(node: ET.Element, name: str, value: str) -> None:
    child = node.find(name)
    if child is None:
        child = ET.SubElement(node, name)
    child.text = value


def connectors(logical: ET.Element) -> set[str]:
    return {
        text(monitor.find("monitorspec"), "connector")
        for monitor in logical.findall("monitor")
        if monitor.find("monitorspec") is not None
    }


def logical_height(logical: ET.Element) -> int | None:
    try:
        scale = float(text(logical, "scale", "1"))
        if scale <= 0:
            return None
        dimensions = []
        for monitor in logical.findall("monitor"):
            mode = monitor.find("mode")
            if mode is None:
                continue
            width = int(text(mode, "width"))
            height = int(text(mode, "height"))
            dimensions.append((width, height))
        if not dimensions:
            return None
        transform = text(logical, "transform", "normal").lower()
        if transform in {"90", "270", "flipped-90", "flipped-270"}:
            height = max(width for width, _ in dimensions)
        else:
            height = max(height for _, height in dimensions)
        return round(height / scale)
    except (TypeError, ValueError, ZeroDivisionError):
        return None


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: gnome-monitors.py MONITORS_XML CONNECTOR", file=sys.stderr)
        return 2

    path = Path(sys.argv[1])
    internal = sys.argv[2]
    if not path.is_file():
        return 0

    try:
        tree = ET.parse(path)
    except ET.ParseError as error:
        print(f"Korunix: no se pudo leer {path}: {error}", file=sys.stderr)
        return 0

    root = tree.getroot()
    changed = False
    for configuration in root.findall("configuration"):
        logicals = configuration.findall("logicalmonitor")
        target = [item for item in logicals if internal in connectors(item)]
        external = [item for item in logicals if internal not in connectors(item)]
        if not target or not external:
            continue

        bottom = 0
        primary_x: str | None = None
        external_with_height = 0
        for item in external:
            height = logical_height(item)
            if height is None:
                continue
            y = int(text(item, "y", "0"))
            bottom = max(bottom, y + height)
            external_with_height += 1
            if text(item, "primary", "no").lower() == "yes":
                primary_x = text(item, "x", "0")

        if not external_with_height:
            continue

        x = primary_x if primary_x is not None else min(
            (text(item, "x", "0") for item in external),
            key=lambda value: int(value),
        )
        for item in target:
            old_x, old_y = text(item, "x", "0"), text(item, "y", "0")
            new_y = str(bottom)
            if old_x != x or old_y != new_y:
                set_text(item, "x", x)
                set_text(item, "y", new_y)
                changed = True

    if not changed:
        return 0

    backup = path.with_name(path.name + ".pre-korunix-layout")
    if not backup.exists():
        shutil.copy2(path, backup)

    handle, temporary = tempfile.mkstemp(prefix=path.name + ".korunix-", dir=path.parent)
    os.close(handle)
    try:
        ET.indent(tree, space="  ")
        tree.write(temporary, encoding="UTF-8", xml_declaration=True)
        os.chmod(temporary, path.stat().st_mode)
        os.replace(temporary, path)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)

    print(f"Korunix: {internal} quedó debajo de los monitores externos en GNOME.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
