#!/bin/bash
set -u

echo "fortivpntray · Install openfortivpn with Homebrew"
echo
result=1
if [[ ! -x /opt/homebrew/bin/brew ]]; then
  echo "Homebrew was not found at /opt/homebrew/bin/brew."
  echo "Install Homebrew from https://brew.sh, then try again."
else
  /opt/homebrew/bin/brew install openfortivpn
  result=$?
  if [[ "$result" -eq 0 ]]; then
    if [[ -x /opt/homebrew/bin/openfortivpn ]]; then
      echo "openfortivpn is ready. Return to fortivpntray Settings and click Refresh."
    else
      echo "openfortivpn was not found after installation. Check the Homebrew output above."
      result=1
    fi
  else
    echo "Installation failed. Check the Homebrew output above, then try again."
  fi
fi
echo
if [[ -t 0 ]]; then
  read -r -p "Press Return to close this installer. " _ || true
fi
exit "$result"
