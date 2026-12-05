#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The name of the project: its folder, and its project on the container runtime.')
parser.add_argument('--runtime',
                    dest='RUNTIME',
                    default="_none_",
                    choices=['ddev', 'docker', 'podman', 'kubernetes'],
                    help='The container runtime to build on: ddev (the default, or container.runtime of settings.yml), docker (Docker Compose), podman or kubernetes.')
parser.add_argument('--line',
                    dest='LINE',
                    default="4.4.1",
                    choices=['4.4.1', '4.3.4'],
                    help='The line of Jekyll: 4.4.1, the latest, or 4.3.4, the line before; both on Ruby 3.4.13. [default %(default)s]')
parser.add_argument('--plain',
                    action='store_true',
                    default=False,
                    help="A bare 'jekyll new' site (its theme, one post) instead of the demo site (made-up notes, a pager, a draft, a future post, an unpublished post, a sitemap).")
parser.add_argument('-i', '--install',
                    action='store_true',
                    default=False,
                    help="Start the site (its first start makes it and builds it) and wait for it to answer.")
parser.add_argument('-l', '--launch',
                    action='store_true',
                    default=False,
                    help='Open its address in a browser when it is ready.')
ARGEOF
