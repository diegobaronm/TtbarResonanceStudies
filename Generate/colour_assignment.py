# colour_assignment.py
# This script assigns colour flow to the interference process LHE file.

import gzip
import sys
import random
import argparse

def opener(path, mode):
    return gzip.open(path, mode + "t") if path.endswith(".gz") else open(path, mode)

def get_args():
    parser = argparse.ArgumentParser(description='Assign colour flow to LHE file.')
    parser.add_argument('input_file', type=str, help='Input LHE file')
    parser.add_argument('output_file', type=str, help='Output LHE file with colour flow assigned')
    return parser.parse_args()

def replace_colour_flow(line, c, ac):
    # This function replaces the colour flow in the line with the provided values.
    fields = line.split()
    fields[4] = str(c)
    fields[5] = str(ac)
    line = " ".join(fields) + "\n"
    return line

def main():
    args = get_args()
    n = 0
    with opener(args.input_file, 'r') as infile, opener(args.output_file, 'w') as outfile:
        for line in infile:
            if line.startswith("<event>"):
                n = 6
            if n == 4:
                line = replace_colour_flow(line, 501, 502)
            if n == 3:
                line = replace_colour_flow(line, 502, 501)
            if n == 2:
                line = replace_colour_flow(line, 503, 0)
            if n == 1:
                line = replace_colour_flow(line, 0, 503)
            outfile.write(line)
            n -= 1

if __name__ == "__main__":
    main()