#!/usr/bin/env python3
"""Check, simulate and build the separate recorded-input ILA demonstration."""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
from datetime import datetime, timezone
from pathlib import Path

from prepare_inputs import verify

ROOT = Path(__file__).resolve().parents[1]
BIN = Path(os.environ.get('VIVADO_BIN', '/tools/Xilinx/Vivado/2024.2/bin'))
TESTS = ['tb_demo_system', 'tb_debounced_input', 'tb_demo_top']


def source_digest():
    value = hashlib.sha256()
    for directory in ['rtl', 'tb', 'data', 'constraints', 'vivado', 'tools']:
        for path in sorted((ROOT / directory).rglob('*')):
            if path.is_file() and '__pycache__' not in path.parts:
                value.update(path.relative_to(ROOT).as_posix().encode())
                value.update(path.read_bytes())
    return value.hexdigest()


def execute(arguments, folder, log):
    print('Running: ' + str(arguments[0]), flush=True)
    with log.open('w') as output:
        result = subprocess.run([str(value) for value in arguments], cwd=folder,
                                stdout=output, stderr=subprocess.STDOUT)
    text = log.read_text(errors='replace')
    if result.returncode or 'ERROR:' in text or 'FATAL' in text:
        raise RuntimeError(f'Command failed ({result.returncode}); inspect {log}\n{text[-3500:]}')
    return text


def simulate():
    verify()
    before = source_digest()
    folder = ROOT / 'build/simulation'
    folder.mkdir(parents=True, exist_ok=True)
    for path in (ROOT / 'data').glob('*.mem'):
        shutil.copy2(path, folder / path.name)
    sources = json.loads((ROOT / 'vivado/source_order.json').read_text())
    execute([BIN / 'xvhdl', '--2008', '--work', 'xil_defaultlib',
             *(ROOT / path for path in sources), *(ROOT / 'tb' / (test + '.vhd') for test in TESTS)],
            folder, folder / 'compile.log')
    passes = {}
    for test in TESTS:
        execute([BIN / 'xelab', '--debug', 'all', 'xil_defaultlib.' + test, '-s', test],
                folder, folder / (test + '_elab.log'))
        script = folder / (test + '_run.tcl')
        script.write_text('log_wave -r /\nrun all\nquit\n')
        output = execute([BIN / 'xsim', test, '-tclbatch', script,
                          '-wdb', test + '.wdb', '-log', test + '_xsim.log'],
                         folder, folder / (test + '_console.log'))
        marker = 'TEST PASS ' + test
        assert marker in output and 'TEST FAIL' not in output
        passes[test] = next(line for line in output.splitlines() if marker in line)
        print(passes[test], flush=True)
    assert before == source_digest(), 'Sources changed during simulation'
    report = dict(status='PASS', timestamp_utc=datetime.now(timezone.utc).isoformat(),
                  source_sha256=before, scope='XSim RTL tests; hardware ILA capture not performed',
                  tests=passes)
    (ROOT / 'evidence/simulation.json').write_text(json.dumps(report, indent=2) + '\n')


def check_gate():
    report = json.loads((ROOT / 'evidence/simulation.json').read_text())
    assert report['status'] == 'PASS' and report['source_sha256'] == source_digest(), \
        'Run python3 tools/demo_flow.py sim for the current sources'
    print('PASS: current-source simulation gate')


def build():
    check_gate()
    folder = ROOT / 'build/logs'
    folder.mkdir(parents=True, exist_ok=True)
    execute([BIN / 'vivado', '-mode', 'batch', '-source', ROOT / 'vivado/build.tcl',
             '-log', folder / 'vivado.log', '-journal', folder / 'vivado.jou'],
            ROOT, folder / 'build_console.log')
    print('BUILD PASS: artifacts/vibration_ila_demo.bit and matching .ltx', flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['check', 'sim', 'gate', 'build'])
    action = parser.parse_args().action
    if action == 'check':
        result = verify()
        print(f"PASS: original source hashes, recorded frames, independent integer results "
              f"({result['validation_run_matches']}/{result['validation_run_frames']})")
    elif action == 'sim':
        simulate()
    elif action == 'gate':
        check_gate()
    else:
        build()


if __name__ == '__main__':
    main()
