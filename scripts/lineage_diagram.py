#!/usr/bin/env python3
"""Generate a Mermaid lineage diagram (sources -> bronze -> silver -> gold ->
exposures) from dbt's manifest.json. GitHub renders Mermaid natively, so the
output (docs/LINEAGE.md) is an interactive-free but always-current lineage view
next to the full interactive graph in `dbt docs serve`.

Usage:  python scripts/lineage_diagram.py [--manifest dbt/target/manifest.json] [--output docs/LINEAGE.md]
"""

from __future__ import annotations

import argparse
import json
from collections import defaultdict
from pathlib import Path

LAYERS = ["source", "bronze", "silver", "gold", "monitoring", "exposure"]
STYLE = {
    "source": "fill:#f1f5f9,stroke:#334155",
    "bronze": "fill:#fdf2e9,stroke:#b45309",
    "silver": "fill:#eef2ff,stroke:#4f46e5",
    "gold": "fill:#fefce8,stroke:#a16207",
    "monitoring": "fill:#f0fdf4,stroke:#15803d",
    "exposure": "fill:#fff7ed,stroke:#ea580c",
}


def layer_of(node: dict) -> str | None:
    if node["resource_type"] == "source":
        return "source"
    if node["resource_type"] == "exposure":
        return "exposure"
    if node["resource_type"] != "model" or not node.get("config", {}).get("enabled", True):
        return None
    for layer in ("bronze", "silver", "gold", "monitoring"):
        if layer in node.get("fqn", []):
            return layer
    return None


def node_id(unique_id: str) -> str:
    return unique_id.replace(".", "_").replace("-", "_")


def label(node: dict) -> str:
    if node["resource_type"] == "source":
        return f"{node['source_name']}.{node['name']}"
    return node["name"]


def build(manifest: dict) -> tuple[str, dict]:
    nodes = {**manifest["nodes"], **manifest["sources"], **manifest.get("exposures", {})}
    layers: dict[str, list[str]] = defaultdict(list)
    for uid, node in nodes.items():
        layer = layer_of(node)
        if layer:
            layers[layer].append(uid)
    keep = {uid for members in layers.values() for uid in members}

    lines = ["flowchart LR"]
    for layer in LAYERS:
        if not layers[layer]:
            continue
        lines.append(f"  subgraph {layer}[{layer.upper()}]")
        lines.append("    direction TB")
        for uid in sorted(layers[layer], key=lambda u: label(nodes[u])):
            lines.append(f'    {node_id(uid)}["{label(nodes[uid])}"]:::{layer}')
        lines.append("  end")
    edges = 0
    for uid in sorted(keep):
        for parent in nodes[uid].get("depends_on", {}).get("nodes", []):
            if parent in keep:
                lines.append(f"  {node_id(parent)} --> {node_id(uid)}")
                edges += 1
    for layer, style in STYLE.items():
        lines.append(f"  classDef {layer} {style}")
    counts = {layer: len(layers[layer]) for layer in LAYERS}
    counts["edges"] = edges
    return "\n".join(lines), counts


def main() -> int:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("--manifest", default="dbt/target/manifest.json")
    parser.add_argument("--output", default="docs/LINEAGE.md")
    args = parser.parse_args()

    mermaid, counts = build(json.loads(Path(args.manifest).read_text()))
    summary = ", ".join(f"{v} {k}" for k, v in counts.items())
    Path(args.output).write_text(
        "# Data lineage\n\n"
        "Generated from `dbt/target/manifest.json` by `scripts/lineage_diagram.py` "
        "(re-run after changing models). For the interactive graph with column-level docs run "
        "`dbt docs generate && dbt docs serve` (http://localhost:8001) or open the GitHub Pages site.\n\n"
        f"**{summary}**\n\n```mermaid\n{mermaid}\n```\n"
    )
    print(f"wrote {args.output}: {summary}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
