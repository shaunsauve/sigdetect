import re
import os

path = 'C:/Users/user/.claude/skills/send/send.sh'
if not os.path.exists(path):
    path = os.path.expanduser('~/.claude/skills/send/send.sh')

with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

# 1. Define SEARCH_GLOB and replace artifact_basename_glob definition
old_def = 'artifact_basename_glob="$(basename "$ARTIFACT_GLOB")"'
new_def = r'''# --- Define Search Glob for Pruning and Version Check ---
# Wildcard version/build parts to match artifact series.
if [[ -n "$FILENAME_PATTERN" ]]; then
  SEARCH_GLOB="$FILENAME_PATTERN"
  SEARCH_GLOB="${SEARCH_GLOB//{project}/$PROJECT_NAME}"
  SEARCH_GLOB="${SEARCH_GLOB//{version}/*}"
  SEARCH_GLOB="${SEARCH_GLOB//{mode}/$MODE}"
  SEARCH_GLOB="${SEARCH_GLOB//{mode^}/$mode_cap}"
  SEARCH_GLOB="${SEARCH_GLOB//{basename}/*}"
else
  # Replace version-like strings and {version} placeholder with *
  SEARCH_GLOB="$(basename "$ARTIFACT_GLOB" | sed -e 's/{version}/*/g' | sed -E 's/v?[0-9]+(\.[0-9]+)*(\+[0-9]+)?(b[0-9]+)?/*/g')"
fi'''

text = text.replace(old_def, new_def)

# 2. Replace artifact_basename_glob with SEARCH_GLOB in compute_bump_warranted
text = text.replace('newest_dest="$(newest_match "$DESTINATION/$artifact_basename_glob")"', 'newest_dest="$(newest_match "$DESTINATION/$SEARCH_GLOB")"')

# 3. Replace pruning block
prune_block_regex = r'# --- Prune destination artifacts ---.*?fi'
new_prune = '''# --- Prune destination artifacts ---
# Keeps exactly one previous version + the new one being sent (Previous + New policy).
shopt -s nullglob
dest_matches=("$DESTINATION"/$SEARCH_GLOB)
shopt -u nullglob

if [[ ${#dest_matches[@]} -gt 1 ]]; then
  # Sort by mtime descending (newest first), keep index 0, delete rest.
  sorted_dest_matches="$(ls -1t "${dest_matches[@]}" 2>/dev/null || true)"
  keep_first=true
  while IFS= read -r old; do
    [[ -n "$old" ]] || continue
    if $keep_first; then
      keep_first=false
      continue
    fi
    rm -f "$old"
    echo "Removed old artifact: $old"
  done <<< "$sorted_dest_matches"
fi'''

text = re.sub(prune_block_regex, new_prune, text, flags=re.DOTALL)

with open(path, 'w', encoding='utf-8', newline='\n') as f:
    f.write(text)

print("Successfully updated send.sh")
