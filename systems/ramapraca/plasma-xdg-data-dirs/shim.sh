# Rebuild plasma-workspace's binary wrappers with one merged XDG_DATA_DIRS tree
# instead of one entry per dependency. Inputs: $orig (original out), $extractCmd.
# Outputs: $out (the shimmed package), $xdgdata (the merged trees).

src=$orig

# Mirror the original as top-level symlinks; paths we change get materialised by own().
mkdir "$out" "$xdgdata"
find "$src" -mindepth 1 -maxdepth 1 -exec ln -st "$out" {} +

# Make the parent dirs of relative path $1 real dirs (children stay symlinks) and drop $1.
own() {
  local p=$out part target parts=()
  [[ $1 == */* ]] && IFS=/ read -ra parts <<<"${1%/*}"
  for part in "${parts[@]}"; do
    p+=/$part
    if [[ -L $p ]]; then
      # KPackage rejects files that canonicalise outside its root, so never split one.
      if [[ -e $p/metadata.json || -e $p/metadata.desktop ]]; then
        echo "plasma-xdg-data-dirs: refusing to split KPackage ${p#"$out"/}" >&2
        exit 1
      fi
      target=$(readlink "$p")
      rm "$p"
      mkdir "$p"
      find "$target" -mindepth 1 -maxdepth 1 -exec ln -st "$p" {} +
    fi
  done
  rm -f "$out/$1"
}

# Merge the dirs in $@ (highest precedence first) into tree $1/share.
mergeTree() {
  local tree=$1/share dir d
  shift
  mkdir -p "$tree"
  # lndir keeps the first link on a clash, which keeps the original precedence.
  for dir in "$@"; do
    [[ -d $dir ]] && lndir -silent "$dir" "$tree"
  done
  # KPackage roots must be single symlinks into their store path, so collapse every dir
  # holding a metadata file back into a link (shallowest first; nested ones then vanish).
  while IFS= read -r d; do
    [[ -d $d && ! -L $d && $(cd "$d" && pwd -P) == "$d" ]] || continue
    target=$(dirname "$(readlink -f "$d"/metadata.*  | head -n1)")
    rm -rf "$d"
    ln -s "$target" "$d"
  done < <(find "$tree" \( -name metadata.json -o -name metadata.desktop \) -printf '%h\n' | sort -u | awk '{ print length, $0 }' | sort -n | cut -d' ' -f2-)
  # Per-package caches describe only their own package, and a merged dir would
  # expose just one of them. Drop them; Qt/KDE fall back to scanning the dirs.
  find "$tree" \( -name icon-theme.cache -o -name mimeinfo.cache \) -delete
  if [[ -d $tree/mime/packages ]]; then
    find "$tree/mime" -mindepth 1 -maxdepth 1 ! -name packages -exec rm -rf {} +
    update-mime-database "$tree/mime"
  fi
}

declare -A trees
nTrees=0

reshim() {
  local exe=$1 kept=() order=() parts=() d key tree rel=${wrapper#"$src"/}
  shift
  while (($#)); do
    if [[ $1 == --prefix && $2 == XDG_DATA_DIRS ]]; then
      if [[ $3 != : ]]; then
        echo "plasma-xdg-data-dirs: unexpected separator '$3' in $rel" >&2
        exit 1
      fi
      # Each --prefix goes in front of the earlier ones.
      IFS=: read -ra parts <<<"$4"
      order=("${parts[@]}" "${order[@]}")
      shift 4
    else
      kept+=("$1")
      shift
    fi
  done
  ((${#order[@]})) || return 0

  # The package's own share stays first, pointing at the shim.
  local deps=()
  for d in "${order[@]}"; do
    [[ $d == "$src/share" ]] || deps+=("$d")
  done
  key="${deps[*]}"
  if [[ -z ${trees[$key]-} ]]; then
    tree=$xdgdata/$nTrees
    mergeTree "$tree" "${deps[@]}"
    trees[$key]=$tree
    nTrees=$((nTrees + 1))
  fi
  tree=${trees[$key]}

  # KWin trusts a client whose /proc/pid/exe (minus .X-wrapped) is its desktop entry's
  # Exec, which now names the shim, so the real binary must be a copy, not a symlink.
  if [[ $exe == "$src"/* ]]; then
    own "${exe#"$src"/}"
    cp "$exe" "$out/${exe#"$src"/}"
    exe=$out/${exe#"$src"/}
  fi
  own "$rel"
  makeBinaryWrapper "$exe" "$out/$rel" "${kept[@]}" \
    --prefix XDG_DATA_DIRS : "$tree/share" \
    --prefix XDG_DATA_DIRS : "$out/share"
  echo "reshimmed $rel"
}

while IFS= read -r -d "" wrapper; do
  cmd=$("$extractCmd" "$wrapper")
  [[ -n $cmd ]] || continue
  eval "reshim ${cmd#makeCWrapper}"
done < <(find "$src/bin" "$src/libexec" -type f -executable ! -name '.*-wrapped' -print0)

# Point units, D-Bus services, desktop and session files at the shim's programs.
sedExpr="s|$src/bin/|$out/bin/|g;s|$src/libexec/|$out/libexec/|g"
while IFS= read -r f; do
  rel=${f#"$src"/}
  own "$rel"
  sed "$sedExpr" "$f" >"$out/$rel"
  chmod --reference="$f" "$out/$rel"
done < <(grep -RlIF -e "$src/bin/" -e "$src/libexec/" "$src" --exclude-dir=bin --exclude-dir=libexec)

# The login manager's session entry starts startplasma-*, the root of the whole session.
cp -r --no-preserve=mode "$origSessions" "$sessions"
find "$sessions" -type f -exec sed -i "$sedExpr" {} +
