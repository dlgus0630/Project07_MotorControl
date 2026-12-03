#!/usr/bin/env python3
"""Select two correctly classified recorded frames without changing samples/model."""
import csv
import hashlib
import json
from collections import defaultdict
from pathlib import Path

from reference_model import features, npu

ROOT = Path(__file__).resolve().parents[1]


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read_windows(path):
    windows = defaultdict(list)
    with path.open(newline='') as stream:
        for row in csv.DictReader(stream):
            windows[int(row['window'])].append(row)
    result = []
    for number, rows in sorted(windows.items()):
        assert len(rows) == 64
        assert [int(row['sample_index']) for row in rows] == list(range(64))
        samples = [int(row['raw_x']) for row in rows]
        assert all(-32768 <= value <= 32767 for value in samples)
        result.append((number, int(rows[0]['label']), samples))
    return result


def pack_bytes(values):
    return sum((int(value) & 255) << (8 * index) for index, value in enumerate(values))


def calculate_selection():
    manifest = json.loads((ROOT / 'data/upstream_manifest.json').read_text())
    for name, original in manifest['files'].items():
        assert sha256(ROOT / name) == original['sha256'], name
    model = json.loads((ROOT / 'data/model.json').read_text())
    selected = []
    correct = 0
    total = 0
    for name, wanted_class in [('normal_50_03.csv', 0), ('fault_ripple_03.csv', 1)]:
        path = ROOT / 'data/source' / name
        candidates = []
        for number, label, samples in read_windows(path):
            feature = features(samples)
            hidden, logits, prediction = npu(feature, model)
            correct += prediction == label
            total += 1
            if prediction == label == wanted_class:
                candidates.append(dict(source_file='data/source/' + name, window=number,
                                       label=label, predicted_class=prediction,
                                       samples=samples, features=feature,
                                       hidden=hidden, logits=logits))
        assert candidates, 'No correctly classified measured frame: ' + name
        selected.append(candidates[0])
    return dict(input_kind='Recorded MPU-6500 X-axis windows, unmodified integers',
                selection='First correctly classified frame of each validation run',
                validation_run_matches=correct, validation_run_frames=total,
                demo_frame_count=2, safety_sequence=[0, 1, 1, 1], frames=selected)


def expected_files(selection):
    frames = selection['frames']
    values = {
        'demo_frames.mem': (16, [sample for frame in frames for sample in frame['samples']]),
        'expected_features.mem': (32, [pack_bytes(frame['features']) for frame in frames]),
        'expected_hidden.mem': (32, [pack_bytes(frame['hidden']) for frame in frames]),
        'expected_logits.mem': (32, [pack_bytes(frame['logits']) for frame in frames]),
        'expected_class.mem': (8, [frame['predicted_class'] for frame in frames]),
    }
    files = {name: ''.join(f'{value & ((1 << bits) - 1):0{bits // 4}x}\n' for value in data)
             for name, (bits, data) in values.items()}
    files['selected_frames.json'] = json.dumps(selection, indent=2) + '\n'
    return files


def verify():
    selection = calculate_selection()
    for name, expected in expected_files(selection).items():
        assert (ROOT / 'data' / name).read_text() == expected, name
    return selection


def main():
    selection = calculate_selection()
    for name, value in expected_files(selection).items():
        (ROOT / 'data' / name).write_text(value)
    print(f"Recorded validation: {selection['validation_run_matches']}/{selection['validation_run_frames']}")
    for frame in selection['frames']:
        print(f"Selected {frame['source_file']} window {frame['window']}: "
              f"class={frame['predicted_class']}, features={frame['features']}, logits={frame['logits']}")


if __name__ == '__main__':
    main()
