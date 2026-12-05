#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The name of a Jekyll project in this folder.')
parser.add_argument('--stop',
                    action='store_true',
                    default=False,
                    help='End the watch that runs (a screen closed without Ctrl-C leaves it running), and start none.')
ARGEOF
