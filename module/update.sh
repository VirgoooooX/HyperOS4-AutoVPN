#!/system/bin/sh
MODDIR=${0%/*}
MODID="auto_flclash_wifi"
REPO="VirgoooooX/HyperOS4-AutoVPN"
UPDATE_JSON_URL="https://github.com/${REPO}/releases/latest/download/update.json"
LOG="$MODDIR/status.log"
WORKDIR="/dev/.auto_flclash_wifi_update"
STAGEDIR="$WORKDIR/stage"
REQUIRED_STAGE_FILES="module.prop service.sh action.sh customize.sh update.sh webroot/index.html"

BB=""
for cand in /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox /data/adb/magisk/busybox /system/bin/busybox; do
  if [ -x "$cand" ]; then
    BB="$cand"
    break
  fi
done

find_curl() {
  if command -v curl >/dev/null 2>&1; then
    command -v curl
    return 0
  fi
  for cand in /data/adb/ksu/bin/curl /data/adb/ap/bin/curl /data/adb/magisk/curl /data/data/com.termux/files/usr/bin/curl; do
    if [ -x "$cand" ]; then
      printf '%s\n' "$cand"
      return 0
    fi
  done
  return 1
}

run_unzip() {
  if command -v unzip >/dev/null 2>&1; then
    unzip -oq "$1" -d "$2"
  elif [ -n "$BB" ]; then
    "$BB" unzip -oq "$1" -d "$2"
  else
    return 127
  fi
}

run_sha256() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" 2>/dev/null | cut -d' ' -f1
  elif [ -n "$BB" ]; then
    "$BB" sha256sum "$1" 2>/dev/null | cut -d' ' -f1
  else
    return 127
  fi
}

run_sha1_stdin() {
  if command -v sha1sum >/dev/null 2>&1; then
    sha1sum 2>/dev/null | cut -d' ' -f1
  elif [ -n "$BB" ]; then
    "$BB" sha1sum 2>/dev/null | cut -d' ' -f1
  else
    return 127
  fi
}

run_b64_decode() {
  if command -v base64 >/dev/null 2>&1; then
    base64 -d "$1" > "$2"
  elif [ -n "$BB" ]; then
    "$BB" base64 -d "$1" > "$2"
  else
    return 127
  fi
}

log_msg() {
  TS=$(date "+%m-%d %H:%M:%S")
  printf '[%s] %s\n' "$TS" "$1" >> "$LOG"
  if [ "$(wc -l < "$LOG" 2>/dev/null || echo 0)" -gt 60 ]; then
    tail -n 40 "$LOG" > "$LOG.tmp" && mv -f "$LOG.tmp" "$LOG"
  fi
}

fail() {
  printf 'ERROR: %s\n' "$1" >&2
  exit 1
}

read_prop() {
  PROP_FILE="$1"
  PROP_KEY="$2"
  [ -f "$PROP_FILE" ] || return 1
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      "${PROP_KEY}="*)
        printf '%s' "${line#${PROP_KEY}=}"
        return 0
        ;;
    esac
  done < "$PROP_FILE"
  return 1
}

validate_tag() {
  case "$1" in
    v[0-9]*) ;;
    *) return 1 ;;
  esac
  case "$1" in
    *[!0-9A-Za-z._-]*|*..*|*/*) return 1 ;;
  esac
  return 0
}

validate_relpath() {
  P="$1"
  [ -n "$P" ] || return 1
  case "$P" in
    /*|*/../*|../*|*/..|..|config.conf|*/config.conf|status.log|*/status.log) return 1 ;;
    *[!0-9A-Za-z._/-]*) return 1 ;;
  esac
  return 0
}

validate_stage_and_install() {
  EXPECTED_TAG="$1"
  SOURCE_LABEL="$2"

  for rel in $REQUIRED_STAGE_FILES; do
    [ -f "$STAGEDIR/$rel" ] || fail "更新包缺少必需文件: $rel"
  done

  NEW_ID=$(read_prop "$STAGEDIR/module.prop" "id")
  NEW_VER=$(read_prop "$STAGEDIR/module.prop" "version")
  [ "$NEW_ID" = "$MODID" ] || fail "模块 ID 不匹配: $NEW_ID"
  if [ -n "$EXPECTED_TAG" ] && [ "$NEW_VER" != "$EXPECTED_TAG" ]; then
    fail "版本校验不匹配: 期望 $EXPECTED_TAG，实际 $NEW_VER"
  fi

  for rel in service.sh action.sh customize.sh update.sh; do
    FIRST_LINE=$(head -n 1 "$STAGEDIR/$rel" 2>/dev/null)
    [ "$FIRST_LINE" = "#!/system/bin/sh" ] || fail "脚本头异常: $rel"
    sh -n "$STAGEDIR/$rel" >/dev/null 2>&1 || fail "Shell 语法校验失败: $rel"
  done

  OLD_VER=$(read_prop "$MODDIR/module.prop" "version")

  (cd "$STAGEDIR" && find . -type f) | while IFS= read -r item; do
    rel="${item#./}"
    case "$rel" in
      ''|config.conf|status.log|META-INF/*) continue ;;
    esac
    validate_relpath "$rel" || continue
    DEST="$MODDIR/$rel"
    DEST_DIR=$(dirname "$DEST")
    mkdir -p "$DEST_DIR" || exit 1
    cp -f "$STAGEDIR/$rel" "$DEST.new" || exit 1
    case "$rel" in
      *.sh) chmod 0755 "$DEST.new" ;;
      *) chmod 0644 "$DEST.new" ;;
    esac
    mv -f "$DEST.new" "$DEST" || exit 1
  done || fail "覆盖模块文件失败"

  rm -rf "$WORKDIR"
  log_msg "热更新完成: ${OLD_VER:-unknown} -> ${NEW_VER} (${SOURCE_LABEL})，保留 config.conf"
  sh "$MODDIR/service.sh" >/dev/null 2>&1
  printf 'OK %s\n' "$NEW_VER"
}

cmd_check_env() {
  HAS_CURL=0
  HAS_UNZIP=0
  HAS_SHA256=0
  HAS_B64=0
  find_curl >/dev/null 2>&1 && HAS_CURL=1
  if command -v unzip >/dev/null 2>&1 || [ -n "$BB" ]; then HAS_UNZIP=1; fi
  if command -v sha256sum >/dev/null 2>&1 || [ -n "$BB" ]; then HAS_SHA256=1; fi
  if command -v base64 >/dev/null 2>&1 || [ -n "$BB" ]; then HAS_B64=1; fi
  printf 'CURL=%s\nUNZIP=%s\nSHA256=%s\nB64=%s\n' "$HAS_CURL" "$HAS_UNZIP" "$HAS_SHA256" "$HAS_B64"
}

cmd_fetch_update_json() {
  CURL_BIN=$(find_curl) || fail "未找到 curl"
  "$CURL_BIN" -fsSL --connect-timeout 15 --max-time 30 "$UPDATE_JSON_URL" || fail "下载 update.json 失败"
}

cmd_apply_zip() {
  TAG="$1"
  ZIP_URL="$2"
  SHA_URL="$3"
  validate_tag "$TAG" || fail "非法版本标签: $TAG"

  PREFIX="https://github.com/${REPO}/releases/download/${TAG}/"
  case "$ZIP_URL" in
    "${PREFIX}"*.zip) ;;
    *) fail "非法 ZIP 下载地址" ;;
  esac
  case "$SHA_URL" in
    "${PREFIX}"SHA256SUMS.txt) ;;
    *) fail "非法校验文件地址" ;;
  esac

  CURL_BIN=$(find_curl) || fail "未找到 curl"
  rm -rf "$WORKDIR"
  mkdir -p "$STAGEDIR" || fail "无法创建临时目录"

  ZIP_FILE="$WORKDIR/update.zip"
  SHA_FILE="$WORKDIR/SHA256SUMS.txt"

  "$CURL_BIN" -fsSL --connect-timeout 15 --max-time 60 -o "$SHA_FILE" "$SHA_URL" || { rm -rf "$WORKDIR"; fail "下载 SHA256SUMS.txt 失败"; }
  "$CURL_BIN" -fsSL --connect-timeout 15 --max-time 120 -o "$ZIP_FILE" "$ZIP_URL" || { rm -rf "$WORKDIR"; fail "下载模块包失败"; }

  read -r EXPECTED_SHA _ < "$SHA_FILE"
  case "$EXPECTED_SHA" in
    ''|*[!0-9a-fA-F]*) rm -rf "$WORKDIR"; fail "SHA256SUMS.txt 格式异常" ;;
  esac
  ACTUAL_SHA=$(run_sha256 "$ZIP_FILE") || { rm -rf "$WORKDIR"; fail "缺少 sha256sum 工具"; }
  EXPECTED_SHA=$(printf '%s' "$EXPECTED_SHA" | tr 'A-F' 'a-f')
  ACTUAL_SHA=$(printf '%s' "$ACTUAL_SHA" | tr 'A-F' 'a-f')
  [ "$ACTUAL_SHA" = "$EXPECTED_SHA" ] || { rm -rf "$WORKDIR"; fail "ZIP SHA-256 校验不通过"; }

  run_unzip "$ZIP_FILE" "$STAGEDIR" || { rm -rf "$WORKDIR"; fail "解压模块包失败"; }
  validate_stage_and_install "$TAG" "zip+sha256"
}

cmd_stage_reset() {
  rm -rf "$WORKDIR"
  mkdir -p "$STAGEDIR" || fail "无法创建临时目录"
  printf 'OK\n'
}

cmd_stage_b64_append() {
  REL="$1"
  DATA="$2"
  validate_relpath "$REL" || fail "非法路径: $REL"
  mkdir -p "$WORKDIR/b64" || fail "无法创建暂存目录"
  KEY=$(printf '%s' "$REL" | tr '/' '_')
  printf '%s' "$DATA" >> "$WORKDIR/b64/$KEY.b64"
}

cmd_stage_b64_commit() {
  REL="$1"
  EXPECTED_GIT_SHA="$2"
  validate_relpath "$REL" || fail "非法路径: $REL"
  KEY=$(printf '%s' "$REL" | tr '/' '_')
  B64_FILE="$WORKDIR/b64/$KEY.b64"
  [ -f "$B64_FILE" ] || fail "缺少暂存分片: $REL"

  DEST="$STAGEDIR/$REL"
  mkdir -p "$(dirname "$DEST")" || fail "无法创建目录"
  run_b64_decode "$B64_FILE" "$DEST" || fail "Base64 解码失败: $REL"
  rm -f "$B64_FILE"

  if [ -n "$EXPECTED_GIT_SHA" ]; then
    HDR_LEN=$(printf 'blob 0\0' | wc -c | tr -d ' \t\r\n')
    if [ "$HDR_LEN" = "7" ]; then
      FSIZE=$(wc -c < "$DEST" | tr -d ' \t\r\n')
      ACTUAL_GIT_SHA=$({ printf 'blob %s\0' "$FSIZE"; cat "$DEST"; } | run_sha1_stdin)
      if [ -n "$ACTUAL_GIT_SHA" ]; then
        EXPECTED_GIT_SHA=$(printf '%s' "$EXPECTED_GIT_SHA" | tr 'A-F' 'a-f')
        ACTUAL_GIT_SHA=$(printf '%s' "$ACTUAL_GIT_SHA" | tr 'A-F' 'a-f')
        [ "$ACTUAL_GIT_SHA" = "$EXPECTED_GIT_SHA" ] || fail "文件 SHA-1 校验失败: $REL"
      fi
    fi
  fi
  printf 'OK\n'
}

cmd_apply_stage() {
  TAG="$1"
  validate_tag "$TAG" || fail "非法版本标签: $TAG"
  validate_stage_and_install "$TAG" "raw+sha1"
}

CMD="$1"
shift 2>/dev/null || true
case "$CMD" in
  check-env) cmd_check_env ;;
  fetch-update-json) cmd_fetch_update_json ;;
  apply-zip) cmd_apply_zip "$@" ;;
  stage-reset) cmd_stage_reset ;;
  stage-b64-append) cmd_stage_b64_append "$@" ;;
  stage-b64-commit) cmd_stage_b64_commit "$@" ;;
  apply-stage) cmd_apply_stage "$@" ;;
  *) fail "未知命令: $CMD" ;;
esac
