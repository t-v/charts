# jellyfin

![Version: 0.1.2](https://img.shields.io/badge/Version-0.1.2-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-jellyfin)](https://artifacthub.io/packages/search?repo=t-v-charts-jellyfin)

Jellyfin media server.

Independent chart rather than the upstream jellyfin/jellyfin one - that
values file is ~592 lines, of which roughly 440 never do anything: a
disabled 132-line NetworkPolicy, a disabled metrics/ServiceMonitor block, and
an `initContainers` key upstream itself marks "DEPRECATED ... will be
removed after 2030". This chart also covers the ImageUpdater CR and a
plugin-config ConfigMap that upstream's chart has nowhere to express.

**Homepage:** <https://jellyfin.org>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/jellyfin/jellyfin>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| affinity.nodeAffinity.preferredDuringSchedulingIgnoredDuringExecution[0].preference.matchExpressions[0].key | string | `"node-role.kubernetes.io/control-plane"` |  |
| affinity.nodeAffinity.preferredDuringSchedulingIgnoredDuringExecution[0].preference.matchExpressions[0].operator | string | `"Exists"` |  |
| affinity.nodeAffinity.preferredDuringSchedulingIgnoredDuringExecution[0].weight | int | `100` |  |
| autoscaling.enabled | bool | `false` |  |
| autoscaling.maxReplicas | int | `100` |  |
| autoscaling.minReplicas | int | `1` |  |
| autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| branding.customCss | string | `""` |  |
| branding.loginDisclaimer | string | `""` |  |
| branding.splashscreenEnabled | bool | `false` |  |
| branding.splashscreenLocation | string | `""` |  |
| configMaps.plugin-configs.data."plugins.tsv" | string | `""` |  |
| extraImages.alpine.repository | string | `"mirror.gcr.io/library/alpine"` |  |
| extraImages.alpine.tag | string | `""` |  |
| extraImages.backup.repository | string | `"quay.io/curl/curl"` |  |
| extraImages.backup.tag | string | `""` |  |
| image.pullPolicy | string | `"IfNotPresent"` |  |
| image.repository | string | `"ghcr.io/jellyfin/jellyfin"` |  |
| image.tag | string | `""` |  |
| imageUpdater.enabled | bool | `false` |  |
| ingress.enabled | bool | `false` |  |
| ingress.hosts | list | `[]` |  |
| initContainers[0].args[0] | string | ``"set -u\nDEST=/config/plugins\nmkdir -p \"$DEST\"\nTAB=$(printf '\\t')\n\n# WARNING: ONE `rm -rf` IS NOT ENOUGH ON A NETWORK FILESYSTEM MOUNT.\n#\n# busybox `rm -rf` walks a directory with readdir while unlinking\n# from it, and on a network filesystem the readdir cookie can go\n# stale mid-walk - so entries are skipped and the final rmdir\n# fails with \"Directory not empty\". This is not a race against\n# another process; strategyType is Recreate, so there is no\n# overlap with a previous pod.\n#\n# Each pass removes what the previous one missed. Returns false if\n# the directory somehow survives, because a HALF-deleted plugin\n# directory is worse than an untouched one - see the debris note\n# below.\nrm_tree() {\n    i=0\n    while [ -e \"$1\" ] && [ \"$i\" -lt 10 ]; do\n        rm -rf \"$1\" 2>/dev/null\n        i=$((i + 1))\n    done\n    [ ! -e \"$1\" ]\n}\n\n# has_assembly <dir> - does this directory hold a loadable plugin?\n#\n# Jellyfin plugins are .NET assemblies, and every plugin here\n# keeps its DLLs at the top level (meta.json lists them by bare\n# filename). A \"<Name>_<version>\" directory with no assembly\n# cannot load, whatever else it contains.\nhas_assembly() {\n    for f in \"$1\"/*.dll; do\n        [ -f \"$f\" ] && return 0\n    done\n    # Nothing at the top level. Look deeper before calling it\n    # debris - deleting a working plugin would be far worse than\n    # keeping a broken one, and this path runs only for\n    # already-suspect directories.\n    [ -n \"$(find \"$1\" -type f -name '*.dll' 2>/dev/null | head -n1)\" ]\n}\n\n# Jellyfin discovers plugins by directory name: \"<Name>_<version>\".\n# `inventory` prints one \"<name><TAB><version>\" row per INSTALLED\n# plugin.\n#\n# The split is at the LAST underscore because plugin names contain\n# both spaces and underscores, and the suffix must be\n# dotted-numeric - \"configurations\" has no version and is not a\n# plugin.\ninventory() {\n    for d in \"$DEST\"/*_*; do\n        [ -d \"$d\" ] || continue\n        b=${d##*/}\n        case \"${b##*_}\" in ''|*[!0-9.]*) continue ;; esac\n        has_assembly \"$d\" || continue\n        printf '%s\\t%s\\n' \"${b%_*}\" \"${b##*_}\"\n    done\n}\n\n# WARNING: A PLUGIN DIRECTORY WITH NO ASSEMBLY IS DEBRIS, AND LEAVING IT\n# IN PLACE MAKES JELLYFIN DELETE THE GOOD COPY. Jellyfin's own\n# DiscoverPlugins() can see two directories for one plugin, pick\n# the WRONG one to clean up, and delete the assembly out of the\n# good copy - marking its meta.json \"status\": \"Deleted\".\n#\n# Debris must also not count as installed, or the seeder below\n# skips the reinstall forever and the plugin stays silently\n# missing.\nfor d in \"$DEST\"/*_*; do\n    [ -d \"$d\" ] || continue\n    b=${d##*/}\n    case \"${b##*_}\" in ''|*[!0-9.]*) continue ;; esac\n    has_assembly \"$d\" && continue\n    if rm_tree \"$d\"; then\n        echo \"debris    $b (no assembly, removed)\"\n    else\n        echo \"DEBRIS STUCK (Jellyfin may delete a good copy)  $b\"\n    fi\ndone\n\n# WARNING: ONE PLUGIN AT TWO VERSIONS IS NOT A HARMLESS LEFTOVER - IT\n# DESTROYS THAT PLUGIN'S CONFIG.\n#\n# Jellyfin loads every directory it finds. A plugin present twice\n# is loaded twice, into two PluginLoadContexts, under one GUID -\n# so its configuration type exists twice and is not castable to\n# itself, and BasePlugin.LoadConfiguration()'s SaveConfiguration()\n# throws mid-write, leaving the settings file as a truncated stub.\n# The config is DESTROYED, not merely unreadable, and because this\n# repeats on every boot, any backup the plugin keeps is\n# overwritten with the same stub.\n#\n# Keep the highest version, delete the rest. Jellyfin attempts\n# this itself on update, but it cannot win a race against an init\n# container that re-creates the directory it just removed - and\n# `rm` on a network filesystem mount can silly-rename a file the\n# server still has open.\ninventory | cut -f1 | sort -u | while IFS= read -r n; do\n    [ -n \"$n\" ] || continue\n    vs=$(inventory | awk -F\"$TAB\" -v n=\"$n\" '$1 == n { print $2 }' | sort -V)\n    [ \"$(echo \"$vs\" | wc -l)\" -gt 1 ] || continue\n    keep=$(echo \"$vs\" | tail -n1)\n    echo \"$vs\" | while IFS= read -r v; do\n        [ \"$v\" != \"$keep\" ] || continue\n        if rm_tree \"$DEST/${n}_${v}\"; then\n            echo \"pruned    $n $v (superseded by $keep)\"\n        else\n            echo \"PRUNE FAILED (Jellyfin may delete $keep)  $n $v\"\n        fi\n    done\ndone\n\nINV=$(mktemp)\ninventory > \"$INV\"\n\n# WARNING: `|| [ -n \"$name\" ]` is REQUIRED, not defensive noise.\n#\n# `read` returns non-zero once it hits EOF, even when it has just\n# read a final line that lacks a trailing newline - and it\n# populates the variables before doing so. A plain `while read`\n# therefore drops the LAST ROW of any such file, silently: no\n# error, the plugin just never appears.\nwhile IFS=\"$TAB\" read -r name version url md5 || [ -n \"${name:-}\" ]; do\n    [ -n \"${name:-}\" ] || continue\n    case \"$name\" in \\#*) continue ;; esac\n\n    # WARNING: \"IS THIS PLUGIN INSTALLED?\", NOT \"IS THIS EXACT VERSION\n    # INSTALLED?\".\n    #\n    # The pinned version is a disaster-recovery floor, not the\n    # desired version. Plugins are added and upgraded through the\n    # Jellyfin UI, and Jellyfin auto-updates them on its own, so\n    # these rows go stale BY DESIGN and are refreshed by a manual\n    # re-capture.\n    #\n    # A version-exact test turns that expected drift into a\n    # reinstall of the OLD version NEXT TO the new one on every\n    # single pod start, which is the duplicate-load failure the\n    # pruner above exists to clean up.\n    have=$(awk -F\"$TAB\" -v n=\"$name\" '$1 == n { print $2 }' \"$INV\")\n    if [ -n \"$have\" ]; then\n        echo \"present   $name $have\"\n        continue\n    fi\n\n    tmp=$(mktemp -d)\n    if ! wget -q -O \"$tmp/p.zip\" \"$url\"; then\n        echo \"DOWNLOAD FAILED (skipping)  $name $version\"\n        rm -rf \"$tmp\"; continue\n    fi\n\n    # A truncated download that unpacks anyway would leave a\n    # plugin Jellyfin cannot load, so the checksum is enforced\n    # rather than advisory.\n    #\n    # WARNING: Folded to lowercase before comparing: manifests do not\n    # agree on case for their published md5 values.\n    sum=$(md5sum \"$tmp/p.zip\" | cut -d' ' -f1 | tr 'A-Z' 'a-z')\n    if [ \"$sum\" != \"$(echo \"$md5\" | tr 'A-Z' 'a-z')\" ]; then\n        echo \"CHECKSUM MISMATCH (skipping)  $name $version\"\n        rm -rf \"$tmp\"; continue\n    fi\n\n    dir=\"$DEST/${name}_${version}\"\n    mkdir -p \"$dir\"\n    if ! unzip -q -o \"$tmp/p.zip\" -d \"$dir\"; then\n        echo \"UNPACK FAILED (skipping)  $name $version\"\n        rm_tree \"$dir\"\n        rm -rf \"$tmp\"; continue\n    fi\n\n    # WARNING: An unpack that succeeds but yields no assembly would be\n    # removed as debris on the next boot and downloaded again on\n    # the one after - a silent loop, with the plugin never\n    # loading in between. Say so loudly instead.\n    if has_assembly \"$dir\"; then\n        echo \"installed $name $version\"\n        printf '%s\\t%s\\n' \"$name\" \"$version\" >> \"$INV\"\n    else\n        echo \"NO ASSEMBLY IN ARCHIVE (check the pinned URL)  $name $version\"\n    fi\n    rm -rf \"$tmp\"\ndone < /seed/plugins.tsv\nrm -f \"$INV\"\nexit 0\n"`` |  |
| initContainers[0].command[0] | string | `"sh"` |  |
| initContainers[0].command[1] | string | `"-c"` |  |
| initContainers[0].image | string | `"{{ include \"common.imageRef\" (dict \"ctx\" . \"key\" \"alpine\") }}"` |  |
| initContainers[0].name | string | `"install-plugins"` |  |
| initContainers[0].volumeMounts[0].mountPath | string | `"/config"` |  |
| initContainers[0].volumeMounts[0].name | string | `"config"` |  |
| initContainers[0].volumeMounts[1].mountPath | string | `"/seed"` |  |
| initContainers[0].volumeMounts[1].name | string | `"plugin-seed"` |  |
| initContainers[0].volumeMounts[1].readOnly | bool | `true` |  |
| initContainers[1].args[0] | string | `"set -u\nDEST=/config/plugins/configurations\nmkdir -p \"$DEST\"\n\n# Credentials are held out of the ConfigMap as __NAME__\n# placeholders and filled from a sealed/encrypted Secret, keyed by\n# file name.\n#\n# TWO escaping passes, in this order, and both are load-bearing:\n#\n#  1. XML. These values land in element text, so a secret\n#     containing & or < makes the ENTIRE file unparseable - and\n#     Jellyfin's response to an unparseable plugin config is to\n#     run the plugin on defaults, with no destinations, silently.\n#  2. sed, on the result, so & | or \\ in the value (including the\n#     & just introduced by step 1) cannot corrupt the\n#     replacement.\nrender() {\n    cp \"$1\" \"$2\"\n    for s in /seed-secrets/*; do\n        [ -e \"$s\" ] || continue\n        k=$(basename \"$s\")\n        v=$(sed -e 's/&/\\&amp;/g' -e 's/</\\&lt;/g' -e 's/>/\\&gt;/g' \"$s\" \\\n            | sed -e 's/[&|\\\\]/\\\\&/g' | tr -d '\\n')\n        sed -i \"s|__${k}__|${v}|g\" \"$2\"\n    done\n}\n\n# Two different contracts, deliberately.\n#\n# Default is SEED-IF-MISSING: the ConfigMap is a disaster-recovery\n# capture and the volume is the source of truth, so a plugin\n# configured in the UI is never stomped.\n#\n# The catch is that this makes those entries WRITE-ONLY from git:\n# edit one and the change syncs green and reaches nothing. Files\n# listed in pluginConfigs.managed opt out - they are rewritten on\n# every start, so git wins and a UI edit to them survives only\n# until the next restart. Opt in per file, and only after\n# capturing the live file first.\nMANAGED=\" {{ .Values.pluginConfigs.managed | join \" \" }} \"\n\nfor src in /seed/*.xml; do\n    [ -e \"$src\" ] || continue\n    f=$(basename \"$src\")\n\n    case \"$MANAGED\" in\n        *\" $f \"*)\n            # Render aside and only then move into place. A\n            # managed file is the one case where this script\n            # DESTROYS working config, so it has to refuse to\n            # install a file that lost its root element.\n            render \"$src\" \"$DEST/$f.new\"\n            if grep -q '</PluginConfiguration>' \"$DEST/$f.new\"; then\n                mv \"$DEST/$f.new\" \"$DEST/$f\"\n                echo \"managed  $f\"\n            else\n                rm -f \"$DEST/$f.new\"\n                echo \"REFUSED (not well-formed, keeping existing)  $f\"\n            fi\n            continue\n            ;;\n    esac\n\n    if [ -e \"$DEST/$f\" ]; then\n        echo \"present  $f\"\n        continue\n    fi\n    render \"$src\" \"$DEST/$f\"\n    echo \"seeded   $f\"\ndone\nexit 0\n"` |  |
| initContainers[1].command[0] | string | `"sh"` |  |
| initContainers[1].command[1] | string | `"-c"` |  |
| initContainers[1].image | string | `"{{ include \"common.imageRef\" (dict \"ctx\" . \"key\" \"alpine\") }}"` |  |
| initContainers[1].name | string | `"seed-plugin-configs"` |  |
| initContainers[1].volumeMounts[0].mountPath | string | `"/config"` |  |
| initContainers[1].volumeMounts[0].name | string | `"config"` |  |
| initContainers[1].volumeMounts[1].mountPath | string | `"/seed"` |  |
| initContainers[1].volumeMounts[1].name | string | `"plugin-seed"` |  |
| initContainers[1].volumeMounts[1].readOnly | bool | `true` |  |
| initContainers[1].volumeMounts[2].mountPath | string | `"/seed-secrets"` |  |
| initContainers[1].volumeMounts[2].name | string | `"plugin-seed-secrets"` |  |
| initContainers[1].volumeMounts[2].readOnly | bool | `true` |  |
| initContainers[2].args[0] | string | ``"set -eu\nmkdir -p /config/config\ncp /branding-src/branding.xml /config/config/branding.xml\necho \"branding.xml written: $(wc -c < /config/config/branding.xml) bytes\"\n\n# Dereference the ConfigMap symlinks into real files - see the\n# volumes section for why. cp without -d follows them, which is\n# what is wanted here: the destination must contain the image\n# data itself, not a link. `|| true`: an empty web-assets\n# ConfigMap (no branding configured) is not an error.\ncp -L /web-assets-src/* /web-assets/ 2>/dev/null || true\necho \"web assets materialised:\"\nls -l /web-assets/ 2>/dev/null || true\n\n# --- Moonfin icons -------------------------------------------------\n#\n# The Moonfin web app is served by the Moonbase plugin FROM THE\n# VOLUME, not from the image, so its icons cannot be mounted the\n# way the Jellyfin ones are - they have to be written into the\n# plugin's own directory. Moonfin's manifest.json references them\n# by relative path, so the filenames are fixed and the\n# destination is not ours to choose.\n#\n# WARNING: Globbed on Moonbase_* rather than a pinned version. The\n# directory carries the plugin version (Moonbase_2.2.0.0), so a\n# pinned path would quietly stop matching after any plugin update\n# and the icons would revert with nothing in any log.\n#\n# WARNING: Re-copied on EVERY start, deliberately. A plugin update\n# installs a fresh frontend/ and takes the stock icons with it;\n# this restores them at the next restart.\n#\n# Absence is NOT an error, on either side: Moonbase may\n# legitimately not be installed, and moonfinIcons.data is empty by\n# default. Failing here would crash-loop the whole server over a\n# missing PWA icon.\nfor FE in /config/plugins/Moonbase_*/frontend; do\n    [ -d \"$FE\" ] || continue\n    [ -e /moonfin-icons/favicon.png ] || continue\n    mkdir -p \"$FE/icons\"\n    cp -L /moonfin-icons/favicon.png \"$FE/favicon.png\"\n    for I in Icon-192 Icon-512 Icon-maskable-192 Icon-maskable-512; do\n        [ -e \"/moonfin-icons/$I.png\" ] || continue\n        cp -L \"/moonfin-icons/$I.png\" \"$FE/icons/$I.png\"\n    done\n    echo \"moonfin icons written to $FE\"\ndone\n"`` |  |
| initContainers[2].command[0] | string | `"sh"` |  |
| initContainers[2].command[1] | string | `"-c"` |  |
| initContainers[2].image | string | `"{{ include \"common.imageRef\" (dict \"ctx\" . \"key\" \"alpine\") }}"` |  |
| initContainers[2].name | string | `"seed-branding"` |  |
| initContainers[2].volumeMounts[0].mountPath | string | `"/config"` |  |
| initContainers[2].volumeMounts[0].name | string | `"config"` |  |
| initContainers[2].volumeMounts[1].mountPath | string | `"/branding-src"` |  |
| initContainers[2].volumeMounts[1].name | string | `"branding"` |  |
| initContainers[2].volumeMounts[1].readOnly | bool | `true` |  |
| initContainers[2].volumeMounts[2].mountPath | string | `"/web-assets-src"` |  |
| initContainers[2].volumeMounts[2].name | string | `"web-assets-src"` |  |
| initContainers[2].volumeMounts[2].readOnly | bool | `true` |  |
| initContainers[2].volumeMounts[3].mountPath | string | `"/web-assets"` |  |
| initContainers[2].volumeMounts[3].name | string | `"web-assets"` |  |
| initContainers[2].volumeMounts[4].mountPath | string | `"/moonfin-icons"` |  |
| initContainers[2].volumeMounts[4].name | string | `"moonfin-icons"` |  |
| initContainers[2].volumeMounts[4].readOnly | bool | `true` |  |
| initContainers[3].args[0] | string | ``"set -eu\nSRC=/jellyfin/jellyfin-web/index.html\nOUT=/web-index/index.html\n\n# Start from the image's own copy, every time. This is what keeps\n# the patch version-agnostic: an upstream index.html change\n# arrives normally and the substitutions are re-applied on top of\n# it.\ncp \"$SRC\" \"$OUT\"\n\n# Match any hash, not the current one. `|| true` because a failed\n# substitution must degrade to the stock icon, never to a\n# crash-loop. There is no <base> tag in this document, so these\n# relative paths resolve against /web/.\nsed -i -E 's#href=\"favicon\\.[A-Za-z0-9]+\\.ico\"#href=\"sin/sin-favicon.ico\"#' \"$OUT\" || true\nsed -i -E 's#href=\"touchicon\\.[A-Za-z0-9]+\\.png\"#href=\"sin/sin-touchicon.png\"#' \"$OUT\" || true\n# The Windows tile is a <meta content=...>, not a <link href=...>,\n# so it needs its own expression.\nsed -i -E 's#content=\"touchicon144\\.[A-Za-z0-9]+\\.png\"#content=\"sin/sin-touchicon.png\"#' \"$OUT\" || true\n\n# WARNING: Sanity-check before this file is allowed to shadow the real\n# one. A truncated or mangled index.html takes the whole web UI\n# down, and this mount would otherwise serve it happily. reactRoot\n# is the mount point the client boots into; if it survived, the\n# document did.\nif ! grep -q 'id=\"reactRoot\"' \"$OUT\"; then\n    echo \"patched index.html failed its sanity check - restoring the original\"\n    cp \"$SRC\" \"$OUT\"\nfi\n\necho \"index.html: $(wc -c < \"$OUT\") bytes\"\necho \"icons now: $(grep -oE 'href=\"(sin/)?[^\"]*(ico|touchicon[^\"]*)\"' \"$OUT\" | tr '\\n' ' ')\"\n"`` |  |
| initContainers[3].command[0] | string | `"sh"` |  |
| initContainers[3].command[1] | string | `"-c"` |  |
| initContainers[3].image | string | `"{{ .Values.image.repository }}:{{ .Values.image.tag | default .Chart.AppVersion }}"` |  |
| initContainers[3].imagePullPolicy | string | `"IfNotPresent"` |  |
| initContainers[3].name | string | `"seed-webindex"` |  |
| initContainers[3].volumeMounts[0].mountPath | string | `"/web-index"` |  |
| initContainers[3].volumeMounts[0].name | string | `"web-index"` |  |
| jobs.backup-db.backoffLimit | int | `2` |  |
| jobs.backup-db.command[0] | string | `"/bin/sh"` |  |
| jobs.backup-db.command[1] | string | `"-c"` |  |
| jobs.backup-db.concurrencyPolicy | string | `"Forbid"` |  |
| jobs.backup-db.enabled | bool | `false` |  |
| jobs.backup-db.env[0].name | string | `"JELLYFIN_API_KEY"` |  |
| jobs.backup-db.env[0].value | string | `""` |  |
| jobs.backup-db.env[1].name | string | `"TIER"` |  |
| jobs.backup-db.env[1].value | string | `"db"` |  |
| jobs.backup-db.env[2].name | string | `"KEEP"` |  |
| jobs.backup-db.env[2].value | string | `"14"` |  |
| jobs.backup-db.env[3].name | string | `"BACKUP_OPTIONS"` |  |
| jobs.backup-db.env[3].value | string | `"{\"Metadata\":false,\"Trickplay\":false,\"Subtitles\":false,\"Database\":true}"` |  |
| jobs.backup-db.env[4].name | string | `"CURL_MAX_TIME"` |  |
| jobs.backup-db.env[4].value | string | `"1800"` |  |
| jobs.backup-db.failedJobsHistoryLimit | int | `3` |  |
| jobs.backup-db.image | string | `"{{ include \"common.imageRef\" (dict \"ctx\" . \"key\" \"backup\") }}"` |  |
| jobs.backup-db.imagePullPolicy | string | `"IfNotPresent"` |  |
| jobs.backup-db.kind | string | `"CronJob"` |  |
| jobs.backup-db.resources.limits.memory | string | `"128Mi"` |  |
| jobs.backup-db.resources.requests.cpu | string | `"10m"` |  |
| jobs.backup-db.resources.requests.memory | string | `"32Mi"` |  |
| jobs.backup-db.restartPolicy | string | `"OnFailure"` |  |
| jobs.backup-db.schedule | string | `"30 3 * * *"` |  |
| jobs.backup-db.script | string | `"set -eu\n\nSTAGE=/staging/data/backups   # where Jellyfin writes today\nDEST=/backup                  # where archives must end up\n\nlog() { echo \"[$(date -Is)] $*\"; }\n\n[ -d \"$DEST\" ] || { log \"FATAL: $DEST is not mounted\" >&2; exit 1; }\n\n# --- 0. adopt anything left by an earlier failed run -------\n# An UNTAGGED archive present before we create ours is by\n# definition from a previous attempt. Move it onto the backup\n# share so it stops filling the staging share.\n#\n# Deliberately NOT deleted. One of these may be the only\n# full/metadata backup that exists anywhere, and a \"keep the\n# N newest\" rule would silently destroy it. Orphans are\n# reported instead, so a human decides.\norphans=0\nfor dir in \"$STAGE\" \"$DEST\"; do\n  [ -d \"$dir\" ] || continue\n  for f in \"$dir\"/jellyfin-backup-*.zip; do\n    [ -e \"$f\" ] || continue\n    b=${f##*/}\n    if [ \"$dir\" = \"$DEST\" ]; then\n      mv -f -- \"$f\" \"$DEST/orphan-$b\"\n    else\n      cp -f -- \"$f\" \"$DEST/.tmp-orphan-$b\"\n      mv -f -- \"$DEST/.tmp-orphan-$b\" \"$DEST/orphan-$b\"\n      rm -f -- \"$f\"\n    fi\n    log \"adopted orphan: $b\"\n    orphans=$((orphans + 1))\n  done\ndone\n[ \"$orphans\" -eq 0 ] || \\\n  log \"WARNING: adopted $orphans orphaned archive(s) from earlier failed runs - review and delete by hand\"\n\n# --- 1. ask Jellyfin for a backup --------------------------\nlog \"starting $TIER backup\"\ncode=$(curl -sS -o /tmp/out.json -w '%{http_code}' \\\n  -X POST \\\n  -H \"Authorization: MediaBrowser Token=${JELLYFIN_API_KEY}\" \\\n  -H \"Content-Type: application/json\" \\\n  --max-time \"$CURL_MAX_TIME\" \\\n  -d \"$BACKUP_OPTIONS\" \\\n  \"http://jellyfin:8096/Backup/Create\")\n\nlog \"HTTP ${code}\"\ncat /tmp/out.json 2>/dev/null || true\necho\n\n# 2xx only. Without this an auth failure would look like success.\ncase \"$code\" in\n  2*) log \"backup created\" ;;\n  *)  log \"FAILED (HTTP ${code})\" >&2; exit 1 ;;\nesac\n\n# Response is one object carrying\n#   \"Path\":\".../data/backups/jellyfin-backup-<ts>.zip\"\nsrc=$(sed -n 's/.*\"Path\":\"\\([^\"]*\\)\".*/\\1/p' /tmp/out.json | sed 's#.*/##')\n[ -n \"$src\" ] || { log \"FATAL: no Path in API response\" >&2; exit 1; }\n\n# --- 2. wait for the archive to become visible -------------\n# It may be written through a DIFFERENT storage client than\n# this pod's, so it does not necessarily appear the instant\n# the API returns. Both locations are polled: which one the\n# server actually used can depend on mount shadowing, and\n# checking both makes this job correct regardless.\nfound=\"\"\ni=0\nwhile [ \"$i\" -lt 60 ]; do\n  if [ -f \"$STAGE/$src\" ]; then found=\"$STAGE/$src\"; break; fi\n  if [ -f \"$DEST/$src\" ];  then found=\"$DEST/$src\";  break; fi\n  i=$((i + 1))\n  sleep 5\ndone\n[ -n \"$found\" ] || {\n  log \"FATAL: $src appeared in neither $STAGE nor $DEST after 300s\" >&2\n  exit 1\n}\nlog \"located $found\"\n\n# --- 3. put it on the backup share, tagged by tier ---------\n# Jellyfin names every archive jellyfin-backup-<ts>.zip\n# regardless of contents, so db and full runs are otherwise\n# indistinguishable on disk and cannot be pruned\n# independently. Copy to a temp name first so an interrupted\n# transfer can never be mistaken for a complete archive.\nif [ \"$found\" = \"$DEST/$src\" ]; then\n  mv -f -- \"$found\" \"$DEST/${TIER}-${src}\"\nelse\n  cp -f -- \"$found\" \"$DEST/.tmp-${TIER}-${src}\"\n  mv -f -- \"$DEST/.tmp-${TIER}-${src}\" \"$DEST/${TIER}-${src}\"\n  rm -f -- \"$found\"\nfi\nlog \"stored ${TIER}-${src} ($(du -h \"$DEST/${TIER}-${src}\" | cut -f1))\"\n\n# --- 4. retention ------------------------------------------\ncd \"$DEST\"\nls -1t \"${TIER}\"-jellyfin-backup-*.zip 2>/dev/null | tail -n +$((KEEP + 1)) | while read -r f; do\n  log \"pruning ${f}\"\n  rm -f -- \"$f\"\ndone\n# A .tmp-* left behind is a transfer that died mid-copy.\nrm -f -- .tmp-*.zip 2>/dev/null || true\n\ndf -h \"$DEST\" | tail -1\nlog \"done\"\n"` |  |
| jobs.backup-db.startingDeadlineSeconds | int | `3600` |  |
| jobs.backup-db.successfulJobsHistoryLimit | int | `3` |  |
| jobs.backup-db.volumeMounts[0].mountPath | string | `"/backup"` |  |
| jobs.backup-db.volumeMounts[0].name | string | `"backup"` |  |
| jobs.backup-db.volumeMounts[1].mountPath | string | `"/staging"` |  |
| jobs.backup-db.volumeMounts[1].name | string | `"staging"` |  |
| jobs.backup-db.volumes[0].emptyDir | object | `{}` |  |
| jobs.backup-db.volumes[0].name | string | `"backup"` |  |
| jobs.backup-db.volumes[1].emptyDir | object | `{}` |  |
| jobs.backup-db.volumes[1].name | string | `"staging"` |  |
| jobs.backup-full.backoffLimit | int | `1` |  |
| jobs.backup-full.command[0] | string | `"/bin/sh"` |  |
| jobs.backup-full.command[1] | string | `"-c"` |  |
| jobs.backup-full.concurrencyPolicy | string | `"Forbid"` |  |
| jobs.backup-full.enabled | bool | `false` |  |
| jobs.backup-full.env[0].name | string | `"JELLYFIN_API_KEY"` |  |
| jobs.backup-full.env[0].value | string | `""` |  |
| jobs.backup-full.env[1].name | string | `"TIER"` |  |
| jobs.backup-full.env[1].value | string | `"full"` |  |
| jobs.backup-full.env[2].name | string | `"KEEP"` |  |
| jobs.backup-full.env[2].value | string | `"2"` |  |
| jobs.backup-full.env[3].name | string | `"BACKUP_OPTIONS"` |  |
| jobs.backup-full.env[3].value | string | `"{\"Metadata\":true,\"Trickplay\":false,\"Subtitles\":true,\"Database\":true}"` |  |
| jobs.backup-full.env[4].name | string | `"CURL_MAX_TIME"` |  |
| jobs.backup-full.env[4].value | string | `"10800"` |  |
| jobs.backup-full.failedJobsHistoryLimit | int | `2` |  |
| jobs.backup-full.image | string | `"{{ include \"common.imageRef\" (dict \"ctx\" . \"key\" \"backup\") }}"` |  |
| jobs.backup-full.imagePullPolicy | string | `"IfNotPresent"` |  |
| jobs.backup-full.kind | string | `"CronJob"` |  |
| jobs.backup-full.resources.limits.memory | string | `"256Mi"` |  |
| jobs.backup-full.resources.requests.cpu | string | `"10m"` |  |
| jobs.backup-full.resources.requests.memory | string | `"64Mi"` |  |
| jobs.backup-full.restartPolicy | string | `"OnFailure"` |  |
| jobs.backup-full.schedule | string | `"30 4 * * 0"` |  |
| jobs.backup-full.script | string | `"set -eu\n\nSTAGE=/staging/data/backups\nDEST=/backup\n\nlog() { echo \"[$(date -Is)] $*\"; }\n\n[ -d \"$DEST\" ] || { log \"FATAL: $DEST is not mounted\" >&2; exit 1; }\n\n# Identical logic to the db job above, different tier. Orphans are\n# adopted onto the backup share, never deleted.\norphans=0\nfor dir in \"$STAGE\" \"$DEST\"; do\n  [ -d \"$dir\" ] || continue\n  for f in \"$dir\"/jellyfin-backup-*.zip; do\n    [ -e \"$f\" ] || continue\n    b=${f##*/}\n    if [ \"$dir\" = \"$DEST\" ]; then\n      mv -f -- \"$f\" \"$DEST/orphan-$b\"\n    else\n      cp -f -- \"$f\" \"$DEST/.tmp-orphan-$b\"\n      mv -f -- \"$DEST/.tmp-orphan-$b\" \"$DEST/orphan-$b\"\n      rm -f -- \"$f\"\n    fi\n    log \"adopted orphan: $b\"\n    orphans=$((orphans + 1))\n  done\ndone\n[ \"$orphans\" -eq 0 ] || \\\n  log \"WARNING: adopted $orphans orphaned archive(s) from earlier failed runs - review and delete by hand\"\n\nlog \"starting $TIER backup (data + metadata)\"\ncode=$(curl -sS -o /tmp/out.json -w '%{http_code}' \\\n  -X POST \\\n  -H \"Authorization: MediaBrowser Token=${JELLYFIN_API_KEY}\" \\\n  -H \"Content-Type: application/json\" \\\n  --max-time \"$CURL_MAX_TIME\" \\\n  -d \"$BACKUP_OPTIONS\" \\\n  \"http://jellyfin:8096/Backup/Create\")\n\nlog \"HTTP ${code}\"\ncat /tmp/out.json 2>/dev/null || true\necho\n\ncase \"$code\" in\n  2*) log \"backup created\" ;;\n  *)  log \"FAILED (HTTP ${code})\" >&2; exit 1 ;;\nesac\n\nsrc=$(sed -n 's/.*\"Path\":\"\\([^\"]*\\)\".*/\\1/p' /tmp/out.json | sed 's#.*/##')\n[ -n \"$src\" ] || { log \"FATAL: no Path in API response\" >&2; exit 1; }\n\nfound=\"\"\ni=0\nwhile [ \"$i\" -lt 60 ]; do\n  if [ -f \"$STAGE/$src\" ]; then found=\"$STAGE/$src\"; break; fi\n  if [ -f \"$DEST/$src\" ];  then found=\"$DEST/$src\";  break; fi\n  i=$((i + 1))\n  sleep 5\ndone\n[ -n \"$found\" ] || {\n  log \"FATAL: $src appeared in neither $STAGE nor $DEST after 300s\" >&2\n  exit 1\n}\nlog \"located $found\"\n\nif [ \"$found\" = \"$DEST/$src\" ]; then\n  mv -f -- \"$found\" \"$DEST/${TIER}-${src}\"\nelse\n  cp -f -- \"$found\" \"$DEST/.tmp-${TIER}-${src}\"\n  mv -f -- \"$DEST/.tmp-${TIER}-${src}\" \"$DEST/${TIER}-${src}\"\n  rm -f -- \"$found\"\nfi\nlog \"stored ${TIER}-${src} ($(du -h \"$DEST/${TIER}-${src}\" | cut -f1))\"\n\ncd \"$DEST\"\nls -1t \"${TIER}\"-jellyfin-backup-*.zip 2>/dev/null | tail -n +$((KEEP + 1)) | while read -r f; do\n  log \"pruning ${f}\"\n  rm -f -- \"$f\"\ndone\nrm -f -- .tmp-*.zip 2>/dev/null || true\n\ndf -h \"$DEST\" | tail -1\nlog \"done\"\n"` |  |
| jobs.backup-full.startingDeadlineSeconds | int | `3600` |  |
| jobs.backup-full.successfulJobsHistoryLimit | int | `2` |  |
| jobs.backup-full.volumeMounts[0].mountPath | string | `"/backup"` |  |
| jobs.backup-full.volumeMounts[0].name | string | `"backup"` |  |
| jobs.backup-full.volumeMounts[1].mountPath | string | `"/staging"` |  |
| jobs.backup-full.volumeMounts[1].name | string | `"staging"` |  |
| jobs.backup-full.volumes[0].emptyDir | object | `{}` |  |
| jobs.backup-full.volumes[0].name | string | `"backup"` |  |
| jobs.backup-full.volumes[1].emptyDir | object | `{}` |  |
| jobs.backup-full.volumes[1].name | string | `"staging"` |  |
| livenessProbe.failureThreshold | int | `60` |  |
| livenessProbe.httpGet.path | string | `"/health"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `10` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.successThreshold | int | `1` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| moonfinIcons.data | object | `{}` |  |
| nodeSelector | object | `{}` |  |
| pluginConfigs.managed | list | `[]` |  |
| podAnnotations."backup.velero.io/backup-volumes" | string | `""` |  |
| podAnnotations.checksum/branding | string | `"{{ toYaml .Values.branding | sha256sum }}"` |  |
| podAnnotations.checksum/moonfinicons | string | `"{{ toYaml .Values.moonfinIcons | sha256sum }}"` |  |
| podAnnotations.checksum/webassets | string | `"{{ toYaml .Values.webAssets | sha256sum }}"` |  |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.httpGet.path | string | `"/health"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `10` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.successThreshold | int | `1` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| replicaCount | int | `1` |  |
| resources.requests.cpu | string | `"1050m"` |  |
| resources.requests.memory | string | `"4096Mi"` |  |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `8096` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| startupProbe.failureThreshold | int | `30` |  |
| startupProbe.initialDelaySeconds | int | `0` |  |
| startupProbe.periodSeconds | int | `10` |  |
| startupProbe.tcpSocket.port | string | `"http"` |  |
| strategyType | string | `"Recreate"` |  |
| tolerations | list | `[]` |  |
| volumeMounts[0].mountPath | string | `"/config"` |  |
| volumeMounts[0].name | string | `"config"` |  |
| volumeMounts[1].mountPath | string | `"/media"` |  |
| volumeMounts[1].name | string | `"media"` |  |
| volumeMounts[2].mountPath | string | `"/cache"` |  |
| volumeMounts[2].name | string | `"cache"` |  |
| volumeMounts[3].mountPath | string | `"/jellyfin/jellyfin-web/sin"` |  |
| volumeMounts[3].name | string | `"web-assets"` |  |
| volumeMounts[3].readOnly | bool | `true` |  |
| volumeMounts[4].mountPath | string | `"/jellyfin/jellyfin-web/index.html"` |  |
| volumeMounts[4].name | string | `"web-index"` |  |
| volumeMounts[4].readOnly | bool | `true` |  |
| volumeMounts[4].subPath | string | `"index.html"` |  |
| volumes[0].emptyDir | object | `{}` |  |
| volumes[0].name | string | `"config"` |  |
| volumes[1].emptyDir | object | `{}` |  |
| volumes[1].name | string | `"media"` |  |
| volumes[2].emptyDir | object | `{}` |  |
| volumes[2].name | string | `"cache"` |  |
| volumes[3].configMap.name | string | `"jellyfin-web-assets"` |  |
| volumes[3].name | string | `"web-assets-src"` |  |
| volumes[4].emptyDir | object | `{}` |  |
| volumes[4].name | string | `"web-assets"` |  |
| volumes[5].configMap.name | string | `"jellyfin-branding"` |  |
| volumes[5].name | string | `"branding"` |  |
| volumes[6].emptyDir | object | `{}` |  |
| volumes[6].name | string | `"web-index"` |  |
| volumes[7].configMap.name | string | `"jellyfin-moonfin-icons"` |  |
| volumes[7].name | string | `"moonfin-icons"` |  |
| volumes[8].configMap.name | string | `"jellyfin-plugin-configs"` |  |
| volumes[8].name | string | `"plugin-seed"` |  |
| volumes[9].name | string | `"plugin-seed-secrets"` |  |
| volumes[9].secret.secretName | string | `"jellyfin-plugin-secrets"` |  |
| webAssets.data | object | `{}` |  |
