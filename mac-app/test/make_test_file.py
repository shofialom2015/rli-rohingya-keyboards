"""Writes the test file that the application reads with --selftest.

python3 make_test_file.py <expect.json from desktop/mac/test/make-expect.py> <layoutD.json> <output>
"""

import json
import sys


def main():
    sequences_path, layout_path, output_path = sys.argv[1:4]
    with open(sequences_path, encoding='utf-8') as file:
        sequences = json.load(file)
    with open(layout_path, encoding='utf-8') as file:
        layout = json.load(file)
    with open(output_path, 'w', encoding='utf-8') as file:
        json.dump({'sequences': sequences, 'layout': layout}, file, ensure_ascii=False)
    print(len(sequences), 'key sequences,', len(layout), 'keys of the layout')


if __name__ == '__main__':
    main()
