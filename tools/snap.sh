#!/bin/zsh
# Snapshots of every page in light and dark, with seed data, on a fresh test store.
# Usage: tools/snap.sh            all pages
#        APP_SNAPSHOT_PAGES=all,settings tools/snap.sh
#        tools/snap.sh -AppleShowScrollBars Always     see the scroll bars as people with a mouse see them
set -u
app=~/Applications/HomeVault.app/Contents/MacOS/HomeVault
store=/tmp/HomeVault-test.store
shots=/tmp/HomeVault-shots
# A crashed run leaves saved window state, and the next launch would wait on a "reopen windows?" alert.
rm -rf ~/Library/Saved\ Application\ State/com.nrg.homevault.savedState
# SwiftUI also persists NavigationSplitView column widths in UserDefaults,
# including whether the sidebar is collapsed. Start every run with it open.
defaults delete com.nrg.homevault "NSSplitView Subview Frames main, SidebarNavigationSplitView" 2>/dev/null || true
# Seed data only fills an empty store, so start from nothing.
rm -f $store $store-shm $store-wal
rm -rf $shots
APP_STORE=$store APP_SEED=1 APP_SNAPSHOT=$shots \
  APP_HOME_ACCESS=${APP_HOME_ACCESS:-granted} \
  APP_CAMERA_ACCESS=${APP_CAMERA_ACCESS:-granted} $app "$@"
