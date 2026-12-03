#!/usr/bin/env python3
"""Preserve the build identity and real ILA captures for later portfolio use."""
import argparse
import hashlib
import json
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def finalize_build():
    summary = json.loads((ROOT / 'artifacts/implementation_summary.json').read_text())
    outputs = ['vibration_ila_demo.bit', 'vibration_ila_demo.ltx', 'demo_routed.dcp',
               'utilization.rpt', 'timing.rpt', 'drc.rpt', 'route_status.rpt']
    for name in outputs:
        assert (ROOT / 'artifacts' / name).is_file(), name
    simulation = json.loads((ROOT / 'evidence/simulation.json').read_text())
    summary.update(status='PASS', board='Digilent Basys 3', tool='Vivado 2024.2',
                   timestamp_utc=datetime.now(timezone.utc).isoformat(),
                   source_sha256=simulation['source_sha256'],
                   input_kind='Replay of original measured MPU-6500 frames',
                   hardware_programmed=False, hardware_capture_performed=False,
                   artifact_sha256={name: sha256(ROOT / 'artifacts' / name) for name in outputs})
    (ROOT / 'artifacts/build_manifest.json').write_text(json.dumps(summary, indent=2) + '\n')
    print('PASS: routed build identity and matching bit/LTX hashes recorded')


def check_artifacts():
    report = json.loads((ROOT / 'artifacts/build_manifest.json').read_text())
    for name in ['vibration_ila_demo.bit', 'vibration_ila_demo.ltx']:
        assert sha256(ROOT / 'artifacts' / name) == report['artifact_sha256'][name], name
    print('PASS: matching build bit/LTX hashes')


def record_capture(folder, experiment, part, core):
    check_artifacts()
    folder = Path(folder).resolve()
    assert folder.is_relative_to(ROOT / 'captures')
    raw_files = [folder / ('capture' + suffix) for suffix in ['.ila', '.csv', '.vcd']]
    assert all(path.is_file() and path.stat().st_size for path in raw_files)
    build = json.loads((ROOT / 'artifacts/build_manifest.json').read_text())
    report = dict(board='Digilent Basys 3', part=part, experiment=experiment,
                  timestamp_utc=datetime.now(timezone.utc).isoformat(),
                  source='Vivado Hardware Manager, upload_hw_ila_data', core_instance=core,
                  input_kind='Replay of original measured MPU-6500 frames',
                  build_artifacts=build['artifact_sha256'],
                  raw_sha256={path.name: sha256(path) for path in raw_files},
                  screenshot_files=[], video_files=[])
    (folder / 'capture_manifest.json').write_text(json.dumps(report, indent=2) + '\n')
    print('Saved real hardware capture and provenance: ' + str(folder))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['finalize-build', 'check-artifacts', 'record'])
    parser.add_argument('--folder')
    parser.add_argument('--experiment')
    parser.add_argument('--part')
    parser.add_argument('--core')
    args = parser.parse_args()
    if args.action == 'finalize-build':
        finalize_build()
    elif args.action == 'check-artifacts':
        check_artifacts()
    else:
        record_capture(args.folder, args.experiment, args.part, args.core)


if __name__ == '__main__':
    main()
