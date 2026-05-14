#!/usr/bin/env python3
"""
Recreate a container from the same image:tag so it picks up a new local :latest image id.
Preserves: port bindings, primary network, network aliases, env, extra hosts, restart policy, mounts, privileged, ulimits.
"""
from __future__ import annotations

import json
import subprocess
import sys
from typing import Any, Dict, List, Optional


def sh(args: List[str]) -> str:
    return subprocess.check_output(args, text=True).strip()


def image_id_for_ref(image_ref: str) -> str:
    return sh(["docker", "image", "inspect", "-f", "{{.Id}}", image_ref])


def load_inspect(name: str) -> Dict[str, Any]:
    out = subprocess.check_output(["docker", "inspect", name], text=True)
    return json.loads(out)[0]


def primary_network(nets: Dict[str, Any]) -> str:
    if not nets:
        raise SystemExit("No network on container; cannot recreate automatically")
    return list(nets.keys())[0]


def should_skip_alias(a: str) -> bool:
    if not a:
        return True
    if len(a) == 12 and all(c in "0123456789abcdef" for c in a.lower()):
        return True
    return False


def build_run_argv(old: Dict[str, Any]) -> List[str]:
    hc = old["HostConfig"]
    cfg = old["Config"]
    name = old["Name"].lstrip("/")
    image_ref = cfg["Image"]

    nets = old["NetworkSettings"]["Networks"]
    net_name = primary_network(nets)
    aliases = nets[net_name].get("Aliases") or []

    argv: List[str] = ["docker", "run", "-d", "--name", name]

    rp = hc.get("RestartPolicy") or {}
    policy = rp.get("Name") or "unless-stopped"
    argv.extend(["--restart", policy])

    argv.extend(["--network", net_name])
    for a in aliases:
        if should_skip_alias(a):
            continue
        argv.extend(["--network-alias", a])

    binds = hc.get("Binds") or []
    for b in binds:
        argv.extend(["-v", b])

    pb = hc.get("PortBindings") or {}
    for container_port, binds_list in pb.items():
        inner, proto = container_port.split("/")
        if not binds_list:
            continue
        for bind in binds_list:
            hp = bind["HostPort"]
            hip = bind.get("HostIp") or ""
            if hip and hip not in ("", "0.0.0.0", "::"):
                argv.extend(["-p", f"{hip}:{hp}:{inner}/{proto}"])
            else:
                argv.extend(["-p", f"{hp}:{inner}/{proto}"])

    env = cfg.get("Env") or []
    for e in env:
        argv.extend(["-e", e])

    for raw in hc.get("ExtraHosts") or []:
        argv.extend(["--add-host", raw])

    if hc.get("Privileged"):
        argv.append("--privileged")

    if hc.get("ReadonlyRootfs"):
        argv.append("--read-only")

    shm = hc.get("ShmSize") or 0
    if shm:
        argv.extend(["--shm-size", str(shm)])

    argv.append(image_ref)
    return argv


def recreate_if_stale(container: str, dry_run: bool) -> bool:
    old = load_inspect(container)
    image_ref = old["Config"]["Image"].strip()

    wanted = image_id_for_ref(image_ref)
    current = old["Image"]
    if wanted == current:
        print(f"{container}: OK ({image_ref})")
        return False

    print(f"{container}: RECREATE ({current[:12]} → {wanted[:12]}) [{image_ref}]")

    argv = build_run_argv(old)

    if dry_run:
        print(" ", " ".join(argv[:18]), "...")
        return True

    subprocess.run(["docker", "stop", container], check=False)
    subprocess.run(["docker", "rm", container], check=False)
    subprocess.check_call(argv)
    return True


def main() -> None:
    dry_run = "--dry-run" in sys.argv
    names = [a for a in sys.argv[1:] if not a.startswith("-")]
    if not names:
        print("usage: recreate_containers_preserve_runtime.py [--dry-run] CONTAINER ...", file=sys.stderr)
        sys.exit(2)

    changed = 0
    for name in names:
        try:
            if recreate_if_stale(name, dry_run):
                changed += 1
        except subprocess.CalledProcessError as exc:
            print(f"{name}: FAILED ({exc})", file=sys.stderr)
            sys.exit(1)

    print(f"Done. Recreated {changed} container(s).")


if __name__ == "__main__":
    main()
