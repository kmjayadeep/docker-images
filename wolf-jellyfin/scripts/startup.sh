#!/bin/bash
set -e

source /opt/gow/launch-comp.sh
# TV mode is the 10-foot UI that works with a gamepad or remote. The server URL is entered once
# on first start and kept in the app's home under Wolf's state folder.
launcher /opt/jellyfin-desktop/AppRun --tv --fullscreen
