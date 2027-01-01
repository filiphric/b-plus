# Sourced by the npm launcher and contributor commands.
if [ -z "${BLOOD:-}" ]; then
  BLOOD=$(command -v blood || printf '%s' "$HOME/.blood/bin/blood")
  if [ ! -x "$BLOOD" ]; then
    echo "Installing Blood 0.0.25 to compile b-plus tests..." >&2
    (
      installer=$(mktemp)
      trap 'rm -f "$installer"' EXIT
      curl -fsSL --retry 2 https://blood-lang.org/install.sh -o "$installer"
      BLOOD_VERSION=0.0.25 sh "$installer" >&2
    )
    [ -x "$BLOOD" ] || { echo "Blood installation failed" >&2; exit 1; }
  fi
fi
export BLOOD
