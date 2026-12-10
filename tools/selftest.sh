#!/bin/zsh
# Runs the in-app self-test against a fresh store in /tmp. Exit code 0 when every check passed.
set -u
rm -rf ~/Library/Saved\ Application\ State/com.nrg.homevault.savedState
store=/tmp/HomeVault-self.store
rm -f $store $store-shm $store-wal
APP_STORE=$store APP_HOME_ACCESS=granted APP_CAMERA_ACCESS=granted ~/Applications/HomeVault.app/Contents/MacOS/HomeVault --selftest
