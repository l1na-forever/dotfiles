#!/bin/bash
set -eo pipefail

_help() {
  cat << EOF
USAGE: $(basename $0) <file>

Uploads the given file to S3, with a random filename (preserving extension).
EOF
}

if [[ -z "$1" ]]; then
  _help
  exit 1
fi
local_path="$1"

if ! [[ -f "$local_path" ]]; then
  echo "$local_path: file does not exist"
  exit 1
fi

# Read bucket and domain from ~/.local/state/cdnsh/config
. $HOME/.local/state/cdnsh/config
# Generate a UUID filename, preserving extension (if any; dotfiles like .bashrc have none)
local_filename=$(basename "$local_path")
content_type_args=()
if [[ "$local_filename" == ?*.?* ]]; then
  remote_filename="$(uuidgen).${local_filename##*.}"
else
  remote_filename="$(uuidgen)"
  # aws s3 cp guesses Content-Type from the extension; without one, detect it from the contents
  # (the CDN sends X-Content-Type-Options: nosniff, so browsers won't guess)
  content_type=$(file --brief --mime "$local_path")
  content_type_args=(--content-type "${content_type%; charset=binary}")
fi
remote_path=$(echo "s3://$bucket/$remote_filename")

# Copy file
aws s3 cp "${content_type_args[@]}" "$local_path" "$remote_path" > /dev/null

# Output a friendly link
echo "https://$domain/$remote_filename"
