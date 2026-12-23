get_latest_vscode_icons_tag() {
  local tag
  tag=$(gh api repos/vscode-icons/vscode-icons/tags --jq '.[0].name // empty') \
    || return
  if [[ -z $tag ]]; then
    printf 'No version tags found in vscode-icons.\n' >&2
    exit 1
  fi
  echo "tag=$tag" >> "$GITHUB_OUTPUT"
}

read_source_version() {
  node --input-type=module -e '
    import packageJson from "./vendor/vscode-icons/package.json"
      with { type: "json" };
    console.log(packageJson.version);
  '
}

update_readme() {
  local version=$1
  if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    printf 'Invalid vscode-icons version: %s\n' "$version" >&2
    exit 2
  fi

  local marker='vscode-icons</a> version: <code>'
  local match_count
  match_count=$(grep -Fc "$marker" README.md || true)
  if [[ $match_count -ne 1 ]]; then
    local error_message='Expected exactly one vscode-icons version in '
    error_message+='README.md; found '
    error_message+="$match_count"
    printf '%s\n' "$error_message" >&2
    exit 1
  fi

  local sed_expression='s|(vscode-icons</a> version: <code>)[0-9]+\.[0-9]+'
  sed_expression+='\.[0-9]+(</code>)|\1'"$version"'\2|'
  sed -i -E "$sed_expression" README.md
}

check_for_changes() {
  if git diff --quiet; then
    echo "changed=false" >> "$GITHUB_OUTPUT"
  else
    echo "changed=true" >> "$GITHUB_OUTPUT"
  fi
}

update_package_version() {
  npm version minor --no-git-tag-version
  local version
  version=$(node -p "JSON.parse(require('node:fs').readFileSync('package.json', 'utf8')).version")
  echo "version=$version" >> "$GITHUB_OUTPUT"
}

publish_package() {
  local package_name
  local package_version
  local registry_result
  package_name=$(node -p "JSON.parse(require('node:fs').readFileSync('package.json', 'utf8')).name")
  package_version=$(node -p "JSON.parse(require('node:fs').readFileSync('package.json', 'utf8')).version")
  if registry_result=$(npm view "$package_name@$package_version" version 2>&1); then
    printf 'Package %s@%s is already published; skipping.\n' \
      "$package_name" "$package_version"
  elif [[ $registry_result == *E404* ]]; then
    npm publish
  else
    printf 'Failed to check npm for %s@%s:\n%s\n' \
      "$package_name" "$package_version" "$registry_result" >&2
    exit 1
  fi
}

stage_package() {
  local package_name
  local package_version
  local registry_result
  package_name=$(node -p "JSON.parse(require('node:fs').readFileSync('package.json', 'utf8')).name")
  package_version=$(node -p "JSON.parse(require('node:fs').readFileSync('package.json', 'utf8')).version")
  if registry_result=$(npm view "$package_name@$package_version" version 2>&1); then
    printf 'Package %s@%s is already published; skipping.\n' \
      "$package_name" "$package_version"
  elif [[ $registry_result == *E404* ]]; then
    npm stage publish
  else
    printf 'Failed to check npm for %s@%s:\n%s\n' \
      "$package_name" "$package_version" "$registry_result" >&2
    exit 1
  fi
}

commit_synced_data() {
  local version=$1
  git config user.name "vscode-icons-bot[bot]"
  git config user.email "vscode-icons-bot[bot]@users.noreply.github.com"
  git add -A -- README.md manifests/ package.json package-lock.json
  git commit -m "chore(icons): sync icons from vscode-icons v$version"
}
