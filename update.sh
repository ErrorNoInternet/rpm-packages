#!/usr/bin/env bash

declare -A anitya_ids=(
    ["7zip/7zip.spec"]=368867
    ["bandwhich/bandwhich.spec"]=236376
    ["breakpad/breakpad.spec"]=373970
    ["btdu/btdu.spec"]=372783
    ["cpptrace/cpptrace.spec"]=378001
    ["croc/croc.spec"]=350834
    ["doggo/doggo.spec"]=373317
    ["dwarfs/dwarfs.spec"]=377534
    ["elephant/elephant.spec"]=383324
    ["eza/eza.spec"]=370028
    ["git-graph/git-graph.spec"]=372785
    ["gtk4-layer-shell/gtk4-layer-shell.spec"]=359774
    ["hwatch/hwatch.spec"]=372787
    ["hyprlock/hyprlock.spec"]=374768
    ["iamb/iamb.spec"]=372778
    ["jujutsu/jujutsu.spec"]=376676
    ["klassy/klassy.spec"]=372810
    ["lowfi/lowfi.spec"]=374761
    ["mergerfs/mergerfs.spec"]=372789
    ["par2cmdline-turbo/par2cmdline-turbo.spec"]=372791
    ["peaclock/peaclock.spec"]=375777
    ["qtengine/qtengine.spec"]=392285
    ["quickshell/quickshell.spec"]=378649
    ["ripdrag/ripdrag.spec"]=372793
    ["rsbkb/rsbkb.spec"]=374101
    ["rust-libvips/rust-libvips.spec"]=373523
    ["scrcpy/scrcpy.spec"]=226924
    ["songrec/songrec.spec"]=376030
    ["swaync/swaync.spec"]=242061
    ["swayosd/swayosd.spec"]=374840
    ["try/try.spec"]=372797
    ["vesktop/vesktop.spec"]=372800
    ["walker/walker.spec"]=372963
    ["wallust/wallust.spec"]=372803
    ["wl-restart/wl-restart.spec"]=373511
    ["wl-screenrec/wl-screenrec.spec"]=373536
    ["yazi/yazi.spec"]=370571
)

declare -A git_forges=(
    ["asmfetch/asmfetch.spec"]=github
    ["hsize/hsize.spec"]=github
    ["kwin-effects/kwin-effects-sliding-notifications.spec"]=github
    ["minefetch/minefetch.spec"]=github
    ["overmask/overmask.spec"]=github
    ["quickshell/quickshell-git.spec"]=github
    ["swaync/swaync-git.spec"]=github
    ["try/try-git.spec"]=github
    ["tz/tz.spec"]=github
    ["unipicker/unipicker.spec"]=github
    ["xwayland-satellite/xwayland-satellite.spec"]=github
)

github_api_headers=(
    -H "Accept: application/vnd.github+json"
    -H "X-GitHub-Api-Version: 2022-11-28"
)

found=false

for file in "${!anitya_ids[@]}"; do
    if [[ -n "$1" ]]; then
        if [[ $1 != *$file ]]; then
            continue
        fi
        file="$1"
    fi
    found=true

    name=$(sed -n "s|^Name:\s\+\(.*\)$|\1|p" "$file" | head -1)
    if grep -q "pypi_name" "$file"; then
        pypi_name=$(sed -n "s|^%global\s\+pypi_name\s\+\(.*\)\$|\1|p" "$file")
        name=${name//%\{pypi_name\}/$pypi_name}
    fi
    echo "> querying versions for $name ($file)..."

    if ! api_response=$(curl -fsSL "https://release-monitoring.org/api/v2/versions/?project_id=${anitya_ids[$file]}") ||
        [[ -z "$api_response" ]]; then
        query_name=$(jq -rn --arg name "$name" '$name|@uri')
        if ! api_response=$(curl -fsSL "https://release-monitoring.org/api/v2/projects/?name=$query_name") ||
            [[ -z "$api_response" ]]; then
            echo -e "couldn't query anitya api for $name! api response: $api_response"
            continue
        fi
    fi

    if ! latest_version=$(echo "$api_response" | jq -r --arg name "$name" '
        if has("items") then
            ((.items | map(select((.name | ascii_downcase) == ($name | ascii_downcase))) | first) // (.items | first))
            | (.latest_version // .version // .stable_versions[0] // .versions[0] // empty)
        else
            .latest_version // .version // .stable_versions[0] // .versions[0] // empty
        end
    ') || [[ -z "$latest_version" ]]; then
        echo -e "couldn't parse versions for $name! api response: $api_response"
        continue
    fi

    latest_version=${latest_version//-/\~}
    current_version=$(sed -n "s|^Version:\s\+\(.*\)$|\1|p" "$file" | head -1)

    if [[ "$current_version" != "$latest_version" ]]; then
        if (git log -1 --pretty="format:%B" "$file" | grep -qE "^update.sh: override.*$latest_version.*$"); then
            echo "ignoring $latest_version for $name as it has been manually overridden"
            continue
        fi

        echo "$name is not up-to-date ($current_version -> $latest_version)! modifying attributes..."
        sed -i "s|^Version:\(\s\+\)$current_version$|Version:\1$latest_version|" "$file"
        sed -i "s|^Release:\(\s\+\)[0-9]\+%{?dist}|Release:\11%{?dist}|" "$file"

        if [[ "$NO_GIT" != "1" ]]; then
            git add "$file"
            git commit -m "$name: $current_version -> $latest_version"
        fi
    fi
done

for file in "${!git_forges[@]}"; do
    if [[ -n "$1" ]]; then
        if [[ $1 != *$file ]]; then
            continue
        fi
        file="$1"
    fi
    found=true

    name=$(sed -n "s|^Name:\s\+\(.*\)$|\1|p" "$file" | head -1)
    echo "> querying commits for $name ($file)..."

    case ${git_forges[$file]} in
    github)
        url=$(sed -n "s|^URL:\s\+\(.*\)$|\1|p" "$file" | head -1)
        owner_repo=$(echo "$url" | sed -n "s|^https://github.com/\(.*\)$|\1|p")

        current_tag=$(sed -n "s|^%global\s\+tag\s\+\(.*\)$|\1|p" "$file" | head -1)
        current_commit=$(sed -n "s|^%global\s\+commit\s\+\(.*\)$|\1|p" "$file" | head -1)
        current_commits=$(sed -n "s|^%global\s\+commits\s\+\(.*\)$|\1|p" "$file" | head -1)
        current_snapdate=$(sed -n "s|^%global\s\+snapdate\s\+\(.*\)$|\1|p" "$file" | head -1)

        api_response_headers=$(mktemp)
        api_response_stdout=$(curl -fsSLD "$api_response_headers" "${github_api_headers[@]}" "https://api.github.com/repos/$owner_repo/commits?per_page=1&page=1")
        api_response_status=$?
        api_response_stderr=$(<"$api_response_headers")
        rm -f "$api_response_headers"
        if [[ "$api_response_status" != 0 ]] || [[ -z "$api_response_stderr" ]] || [[ -z "$api_response_stdout" ]]; then
            echo -e "couldn't query commits from github api for $name! api response: $api_response_stderr $api_response_stdout"
            continue
        fi

        latest_tag=
        if [[ -n "$current_tag" ]]; then
            if ! latest_tag=$(curl -fsSL "${github_api_headers[@]}" "https://api.github.com/repos/$owner_repo/tags?per_page=1" | jq -r '.[0].name // empty' | sed -n 's|^v\(.*\)$|\1|p') ||
                [[ -z "$latest_tag" ]]; then
                echo -e "couldn't query tags from github api for $name! api response: $api_response"
                continue
            fi
        fi

        if ! latest_commit=$(echo "$api_response_stdout" | jq -r ".[0].sha") || [[ -z "$latest_commit" ]]; then
            echo -e "couldn't parse commit hash for $name! api response: $api_response_stderr $api_response_stdout"
            continue
        fi

        latest_commits=
        if [[ -n "$current_commits" ]]; then
            if ! latest_commits=$(echo "$api_response_stderr" | sed -n 's|.*[?&]page=\([0-9]\+\)>; rel="last"\r$|\1|p'); then
                echo -e "couldn't parse commit count for $name! api response: $api_response_stderr $api_response_stdout"
                continue
            fi
            latest_commits=${latest_commits:-1}
        fi

        if ! latest_snapdate=$(date +"%Y%m%d" -d"$(echo "$api_response_stdout" | jq -r ".[0].commit.committer.date")") ||
            [[ -z "$latest_snapdate" ]]; then
            echo -e "couldn't parse commit date for $name! api response: $api_response_stderr $api_response_stdout"
            continue
        fi
        ;;
    esac

    if [[ "$current_commit" != "$latest_commit" ]] || { [[ -n "$current_commits" ]] && ((current_commits < latest_commits)); }; then
        echo "$name is not up-to-date ($current_commit @ $current_snapdate -> $latest_commit @ $latest_snapdate)! modifying attributes..."

        if [[ -n "$current_tag" ]]; then
            sed -i "s|^%global\(\s\+\)tag\(\s\+\)$current_tag$|%global\1tag\2$latest_tag|" "$file"
        fi
        sed -i "s|^%global\(\s\+\)commit\(\s\+\)$current_commit$|%global\1commit\2$latest_commit|" "$file"
        if [[ -n "$current_commits" ]]; then
            sed -i "s|^%global\(\s\+\)commits\(\s\+\)$current_commits$|%global\1commits\2$latest_commits|" "$file"
        fi
        sed -i "s|^%global\(\s\+\)snapdate\(\s\+\)$current_snapdate$|%global\1snapdate\2$latest_snapdate|" "$file"
        sed -i "s|^Release:\(\s\+\)[0-9]\+%{?dist}|Release:\11%{?dist}|" "$file"

        if [[ "$NO_GIT" != "1" ]]; then
            git add "$file"
            git commit -F<(echo -e "$name: ${current_snapdate}g${current_commit:0:7} -> ${latest_snapdate}g${latest_commit:0:7}\n\n$url\n- $current_commit\n+ $latest_commit")
        fi
    fi
done

if [[ "$NO_GIT" != "1" ]]; then
    echo "> updating submodules..."
    git submodule update --recursive --remote --init
    if [[ "$(git status -s)" ]]; then
        modified_submodules=$(git diff --name-status | grep "^M" | cut -f2 | cut -d'/' -f1)
        git add .
        git commit -m "treewide: update submodules"
    fi

    git pull
    git push

    if [[ -n "$modified_submodules" ]] && [[ -n "$COPR_API_CREDENTIALS" ]]; then
        echo "> triggering copr builds..."

        pip install copr-cli
        echo -e "$COPR_API_CREDENTIALS" >~/.config/copr

        for package in $modified_submodules; do
            ~/.local/bin/copr-cli build-package errornointernet/packages --nowait --name "$package"
        done
    fi
fi

if ! $found; then
    exit 2
fi
