find_changed_files() {
  [[ -z "$BASE_SHA" ]] \
    && BASE_SHA=$(git rev-parse "$HEAD_SHA^" 2> /dev/null || echo 0)
  # A shallow clone may not contain the base commit. Fetch it, or fall
  # back to linting everything.
  if [[ ! "$BASE_SHA" =~ ^0+$ ]]; then
    git cat-file -e "$BASE_SHA^{commit}" 2> /dev/null \
      || git fetch -q --no-tags --depth=1 origin "$BASE_SHA" 2> /dev/null \
      || BASE_SHA=0
  fi
  [[ "$BASE_SHA" =~ ^0+$ ]] \
    && BASE_SHA=$(git hash-object -t tree /dev/null)
  git diff --name-only -z --diff-filter=ACMR \
    "$BASE_SHA" "$HEAD_SHA" > "$RUNNER_TEMP/changed-files"
  for task_name in prettier eslint markdown svg; do
    : > "$RUNNER_TEMP/$task_name-files"
  done
  while IFS= read -r -d '' file_path; do
    [[ -f "$file_path" ]] || continue
    printf '%s\0' "$file_path" >> "$RUNNER_TEMP/prettier-files"
    case "$file_path" in
      *.js | *.cjs | *.mjs | *.jsx | *.ts | *.tsx)
        task_name=eslint
        ;;
      *.md)
        task_name=markdown
        ;;
      *.svg)
        task_name=svg
        ;;
      *)
        continue
        ;;
    esac
    printf '%s\0' "$file_path" >> "$RUNNER_TEMP/$task_name-files"
  done < "$RUNNER_TEMP/changed-files"
}
